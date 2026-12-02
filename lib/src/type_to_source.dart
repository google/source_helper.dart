// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

/// Returns Dart source for [type] that is valid inside [library], including
/// in its `part` files.
///
/// A class, enum, mixin, extension type or type alias that [library] imports
/// with a prefix is written with that prefix: `prefix.Name`.
///
/// A type alias is written by name when [library] can refer to it. Otherwise
/// the aliased type is written instead, which is what happens for a private
/// alias, or one that is not imported, on an inherited member.
///
/// If a declaration (including `dynamic` or `Never` when hidden from
/// `dart:core`) cannot be referred to in [library], [onUnresolvable] is called
/// with that [Element] and its return value is used as the type name; if
/// [onUnresolvable] is omitted, an [UnsupportedError] is thrown.
///
/// Throws an [UnsupportedError] for an [InvalidType].
String typeToSource(
  DartType type, {
  required LibraryElement library,
  String Function(Element)? onUnresolvable,
}) => _TypeWriter(library, onUnresolvable).write(type);

final class _TypeWriter {
  final LibraryElement _library;
  final String Function(Element)? _onUnresolvable;
  final _typeParameterNames = <TypeParameterElement, String>{};
  final _unresolvableNames = <Element, String>{};

  _TypeWriter(this._library, this._onUnresolvable);

  String write(DartType type) {
    if (type.alias case final alias?) {
      if (_reference(alias.element) case final name?) {
        final suffix =
            type.nullabilitySuffix == NullabilitySuffix.question &&
                alias.element
                        .instantiate(
                          typeArguments: alias.typeArguments,
                          nullabilitySuffix: NullabilitySuffix.none,
                        )
                        .nullabilitySuffix !=
                    NullabilitySuffix.question
            ? '?'
            : '';
        return '$name${_typeArguments(alias.typeArguments)}$suffix';
      }
    }
    return switch (type) {
      InterfaceType() =>
        '${_resolve(type.element)}'
            '${_typeArguments(type.typeArguments)}'
            '${_suffix(type.nullabilitySuffix)}',
      TypeParameterType() =>
        '${_typeParameterNames[type.element] ?? type.element.name}'
            '${_suffix(type.nullabilitySuffix)}',
      DynamicType() => _resolve(type.element!),
      NeverType() =>
        '${_resolve(type.element!)}'
            '${_suffix(type.nullabilitySuffix)}',
      RecordType() => _record(type),
      FunctionType() => _function(type),
      InvalidType() => throw UnsupportedError(
        'Cannot write source for an InvalidType.',
      ),
      // VoidType (and any other DartType without declarations).
      _ => type.getDisplayString(),
    };
  }

  /// Returns how [_library] refers to [element], or delegates to
  /// [_onUnresolvable] (throwing [UnsupportedError] by default).
  String _resolve(Element element) =>
      _reference(element) ?? _unresolvable(element);

  String _unresolvable(Element element) {
    if (_onUnresolvable case final callback?) {
      return _unresolvableNames[element] ??= callback(element);
    }
    final source = switch (element.library?.uri) {
      final uri? => ' from `$uri`',
      null => '',
    };
    throw UnsupportedError(
      'Cannot refer to `${element.displayName}`$source in `${_library.uri}`.',
    );
  }

  /// How [_library] refers to [element]: `Name`, `prefix.Name`, or `null` if
  /// it cannot.
  String? _reference(Element element) {
    if (element.name case final name?) {
      final fragment = _library.firstFragment;
      if (fragment.scope.lookup(name).getter == element) {
        return name;
      }
      for (final prefix in fragment.prefixes.where(_isUsablePrefix)) {
        if (prefix.scope.lookup(name).getter == element) {
          return '${prefix.name}.$name';
        }
      }
    }
    return null;
  }

  bool _isUsablePrefix(PrefixElement prefix) {
    final name = prefix.name;
    return name != null &&
        name != '_' &&
        !prefix.fragments.any((f) => f.isDeferred);
  }

  String _typeArguments(List<DartType> arguments) =>
      arguments.isEmpty ? '' : '<${arguments.map(write).join(', ')}>';

  String _suffix(NullabilitySuffix suffix) =>
      suffix == NullabilitySuffix.question ? '?' : '';

  String _record(RecordType type) {
    final positional = type.positionalFields.map((f) => write(f.type));
    final named = type.namedFields.map((f) => '${write(f.type)} ${f.name}');
    final parts = [
      ...positional,
      if (named.isNotEmpty) '{${named.join(', ')}}',
    ];
    final trailingComma =
        type.positionalFields.length == 1 && type.namedFields.isEmpty
        ? ','
        : '';
    return '(${parts.join(', ')}$trailingComma)'
        '${_suffix(type.nullabilitySuffix)}';
  }

  String _function(FunctionType type) {
    final typeParameters = type.typeParameters;
    if (typeParameters.isNotEmpty) {
      _bindTypeParameters(type);
    }
    final renderedTypeParameters = typeParameters
        .map(
          (p) => switch (p.bound) {
            null => _typeParameterNames[p]!,
            final bound => '${_typeParameterNames[p]!} extends ${write(bound)}',
          },
        )
        .toList();
    final parameters = type.formalParameters;
    final required = parameters
        .where((p) => p.isRequiredPositional)
        .map((p) => write(p.type));
    final optional = parameters
        .where((p) => p.isOptionalPositional)
        .map((p) => write(p.type));
    final named = parameters
        .where((p) => p.isNamed)
        .map(
          (p) =>
              '${p.isRequiredNamed ? 'required ' : ''}'
              '${write(p.type)} ${p.name!}',
        );
    final parts = [
      ...required,
      if (optional.isNotEmpty) '[${optional.join(', ')}]',
      if (named.isNotEmpty) '{${named.join(', ')}}',
    ];
    final typeParamList = renderedTypeParameters.isEmpty
        ? ''
        : '<${renderedTypeParameters.join(', ')}>';
    final result =
        '${write(type.returnType)} Function$typeParamList'
        '(${parts.join(', ')})${_suffix(type.nullabilitySuffix)}';
    typeParameters.forEach(_typeParameterNames.remove);
    return result;
  }

  void _bindTypeParameters(FunctionType type) {
    final used = {..._typeParameterNames.values};
    _collectFunction(type, const {}, used);
    final siblingNames = {for (final p in type.typeParameters) p.name!};
    for (final p in type.typeParameters) {
      final base = p.name!;
      var name = base;
      if (used.contains(name)) {
        var i = 1;
        while (used.contains('$base$i') || siblingNames.contains('$base$i')) {
          i++;
        }
        name = '$base$i';
      }
      used.add(name);
      _typeParameterNames[p] = name;
    }
  }

  void _collectFunction(
    FunctionType type,
    Set<TypeParameterElement> bound,
    Set<String> names,
  ) {
    final nested = {...bound, ...type.typeParameters};
    _collectAll(
      [
        type.returnType,
        ...type.typeParameters.map((p) => p.bound).nonNulls,
        ...type.formalParameters.map((p) => p.type),
      ],
      nested,
      names,
    );
  }

  void _collectAll(
    Iterable<DartType> types,
    Set<TypeParameterElement> bound,
    Set<String> names,
  ) {
    for (final type in types) {
      _collectNames(type, bound, names);
    }
  }

  void _collectNames(
    DartType type,
    Set<TypeParameterElement> bound,
    Set<String> names,
  ) {
    if (type.alias case final alias?) {
      if (_reference(alias.element) case final ref?) {
        _addLeadingIdentifier(names, ref);
        _collectAll(alias.typeArguments, bound, names);
        return;
      }
    }
    switch (type) {
      case InterfaceType():
        _addLeadingIdentifier(names, _resolve(type.element));
        _collectAll(type.typeArguments, bound, names);
      case TypeParameterType() when !bound.contains(type.element):
        _addLeadingIdentifier(
          names,
          _typeParameterNames[type.element] ?? type.element.name!,
        );
      case DynamicType() || NeverType():
        _addLeadingIdentifier(names, _resolve(type.element!));
      case RecordType():
        _collectAll(
          [
            ...type.positionalFields.map((f) => f.type),
            ...type.namedFields.map((f) => f.type),
          ],
          bound,
          names,
        );
      case FunctionType():
        _collectFunction(type, bound, names);
      case _:
        break;
    }
  }

  void _addLeadingIdentifier(Set<String> names, String reference) {
    final dot = reference.indexOf('.');
    names.add(dot == -1 ? reference : reference.substring(0, dot));
  }
}
