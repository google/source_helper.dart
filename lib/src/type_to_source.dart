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
import 'package:source_gen/source_gen.dart';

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
/// When [nullable] is `null` (the default), [type]'s own nullability is
/// preserved. When [nullable] is `true`, the outer type is rendered as nullable
/// without doubling `?` (leaving already-nullable types such as `dynamic`,
/// `void`, `Null`, `FutureOr<int?>`, and nullable type aliases unchanged). When
/// [nullable] is `false`, any outer `?` is omitted, preserving aliases whose
/// expanded type has no outer `?` (including `dynamic`, `void`, `Null`, and
/// `FutureOr<int?>`) and expanding aliases ending in `?` (such as
/// `typedef Opt = int?;`) to their underlying type without `?`.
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
  bool? nullable,
  String Function(Element)? onUnresolvable,
}) => _TypeWriter(library, onUnresolvable).write(type, nullable: nullable);

/// Package-private entry point for `typeParameterListCode` so bound lookup
/// skips prefixes and unprefixed names shadowed by declaration type parameters.
String writeTypeToSource(
  DartType type, {
  required LibraryElement library,
  String Function(Element)? onUnresolvable,
  Set<String> shadowedNames = const {},
}) => _TypeWriter(
  library,
  onUnresolvable,
  shadowedNames: shadowedNames,
).write(type);

/// Returns Dart source referring to [element] that is valid inside [library],
/// including in its `part` files.
///
/// Supports top-level declarations (classes, enums, mixins, extension types,
/// named extensions, type aliases, top-level functions, top-level variables,
/// top-level getters, `dynamic`, and `Never`) as well as constructors and
/// static members (static methods, static fields including enum constants, and
/// static getters) on interfaces and named extensions.
///
/// Unnamed constructors resolve to their enclosing class (`Class` or
/// `prefix.Class`); named constructors and static members resolve to
/// `Owner.member` or `prefix.Owner.member`.
///
/// Throws an [UnsupportedError] for elements that cannot be referenced by a
/// top-level or static name (such as instance members, local declarations,
/// setters, or unnamed extensions).
///
/// If [element] (or its enclosing declaration) cannot be referred to in
/// [library], [onUnresolvable] is called with that [Element] and its return
/// value is used; if [onUnresolvable] is omitted, an [UnsupportedError] is
/// thrown. When a private named constructor or private static member itself is
/// unresolvable, the return value replaces the entire reference; when only the
/// enclosing declaration is unresolvable, it replaces the owner name (with
/// `.member` appended for named constructors and static members).
String elementToSource(
  Element element, {
  required LibraryElement library,
  String Function(Element)? onUnresolvable,
}) => _TypeWriter(library, onUnresolvable).writeElement(element);

/// Like [elementToSource], but returns `null` instead of throwing when
/// [element] (or its enclosing declaration) cannot be referred to in [library].
///
/// Still throws an [UnsupportedError] for unsupported element kinds (such as
/// instance members, local declarations, setters, or unnamed extensions).
String? tryElementToSource(
  Element element, {
  required LibraryElement library,
}) => _TypeWriter(library, null).tryWriteElement(element);

/// Returns Dart source for accessing static members (such as enum constants or
/// static methods) on [type] inside [library].
///
/// Unwraps leading type-parameter aliases (`typedef Id<T> = T`), omits type
/// arguments (without resolving them) and outer `?`, and preserves visible
/// non-identity type aliases (including aliases to hidden declarations).
///
/// Throws an [UnsupportedError] if [type] (after unwrapping type-parameter
/// aliases) is not an [InterfaceType] or is `FutureOr`.
///
/// If the target declaration cannot be referred to in [library],
/// [onUnresolvable] is called with that [Element]; if [onUnresolvable] is
/// omitted, an [UnsupportedError] is thrown.
String staticTargetToSource(
  DartType type, {
  required LibraryElement library,
  String Function(Element)? onUnresolvable,
}) => _TypeWriter(
  library,
  onUnresolvable,
).writeTarget(type, includeTypeArguments: false);

/// Returns Dart source for invoking a constructor on [type] inside [library].
///
/// Unwraps leading type-parameter aliases (`typedef Id<T> = T`), omits any
/// outer `?`, and preserves type arguments and visible non-identity type
/// aliases.
///
/// Throws an [UnsupportedError] if [type] (after unwrapping type-parameter
/// aliases) is not an [InterfaceType] or is `FutureOr`.
///
/// If a referenced declaration cannot be referred to in [library],
/// [onUnresolvable] is called with that [Element]; if [onUnresolvable] is
/// omitted, an [UnsupportedError] is thrown.
String constructorTargetToSource(
  DartType type, {
  required LibraryElement library,
  String Function(Element)? onUnresolvable,
}) => _TypeWriter(
  library,
  onUnresolvable,
).writeTarget(type, includeTypeArguments: true);

/// Throws an [InvalidGenerationSourceError] explaining why [element] cannot be
/// referred to in [library], with actionable guidance (private declaration,
/// shadowed name requiring a prefixed import, or missing import).
///
/// Intended for use from the `onUnresolvable` callback of [typeToSource],
/// [elementToSource], [staticTargetToSource], [constructorTargetToSource], and
/// `typeParameterListCode`, for example:
///
/// ```dart
/// typeToSource(
///   type,
///   library: library,
///   onUnresolvable: (e) => throwUnresolvableElement(e, library),
/// )
/// ```
///
/// Because the return type is [Never], it can also be called directly (for
/// example,
/// `tryElementToSource(e, library: lib) ?? throwUnresolvableElement(e, lib)`).
Never throwUnresolvableElement(Element element, LibraryElement library) {
  final name = element.displayName;
  final source = switch (element.library?.uri) {
    final uri? => ' from `$uri`',
    null => '',
  };
  final existing = library.firstFragment.scope.lookup(name);
  final hint = element.isPrivate
      ? '`$name` is private to its declaring library.'
      : existing.getter != null || existing.setter != null
      ? 'Add a prefixed import for `$name`.'
      : 'Add an import for `$name`.';
  throw InvalidGenerationSourceError(
    'Cannot refer to `$name`$source in `${library.uri}`. $hint',
    element: element,
  );
}

final class _TypeWriter {
  final LibraryElement _library;
  final String Function(Element)? _onUnresolvable;
  final Set<String> _shadowedNames;
  final _typeParameterNames = <TypeParameterElement, String>{};
  final _unresolvableNames = <Element, String>{};

  _TypeWriter(
    this._library,
    this._onUnresolvable, {
    Set<String> shadowedNames = const {},
  }) : _shadowedNames = shadowedNames;

  String write(DartType type, {bool? nullable}) {
    if (type.alias case final alias?) {
      if (_reference(alias.element) case final name?) {
        final writtenAlias = _tryWriteAlias(
          type,
          alias,
          name,
          nullable: nullable,
        );
        if (writtenAlias != null) {
          return writtenAlias;
        }
      }
    }
    return switch (type) {
      InterfaceType() => _interfaceType(type, nullable: nullable),
      TypeParameterType() =>
        '${_typeParameterNames[type.element] ?? type.element.name}'
            '${_suffix(type.nullabilitySuffix, nullable: nullable)}',
      DynamicType() => _resolve(type.element!),
      NeverType() =>
        '${_resolve(type.element!)}'
            '${_suffix(type.nullabilitySuffix, nullable: nullable)}',
      RecordType() => _record(type, nullable: nullable),
      FunctionType() => _function(type, nullable: nullable),
      InvalidType() => throw UnsupportedError(
        'Cannot write source for an InvalidType.',
      ),
      // VoidType (and any other DartType without declarations).
      _ => type.getDisplayString(),
    };
  }

  String _interfaceType(InterfaceType type, {required bool? nullable}) {
    final suffix =
        type.isDartCoreNull ||
            (nullable == true &&
                type.nullabilitySuffix != NullabilitySuffix.question &&
                _library.typeSystem.isNullable(type))
        ? ''
        : _suffix(type.nullabilitySuffix, nullable: nullable);
    return '${_resolve(type.element)}'
        '${_typeArguments(type.typeArguments)}$suffix';
  }

  String? _tryWriteAlias(
    DartType type,
    InstantiatedTypeAliasElement alias,
    String name, {
    required bool? nullable,
  }) {
    if (nullable == null &&
        type.nullabilitySuffix != NullabilitySuffix.question) {
      return '$name${_typeArguments(alias.typeArguments)}';
    }
    final instantiated = alias.element.instantiate(
      typeArguments: alias.typeArguments,
      nullabilitySuffix: NullabilitySuffix.none,
    );
    final hasQuestion =
        instantiated.nullabilitySuffix == NullabilitySuffix.question;
    if (nullable == false && hasQuestion) {
      // Alias expands to a `T?` type (e.g. `typedef Opt = int?;`): fall through
      // to write the underlying type without the outer `?`.
      return null;
    }
    final wantQuestion =
        !_library.typeSystem.isNullable(instantiated) &&
        (nullable ?? type.nullabilitySuffix == NullabilitySuffix.question);
    final suffix = wantQuestion ? '?' : '';
    return '$name${_typeArguments(alias.typeArguments)}$suffix';
  }

  String writeTarget(DartType type, {required bool includeTypeArguments}) {
    final unwrapped = _unwrapTypeParameterAlias(type);
    if (unwrapped is! InterfaceType || unwrapped.isDartAsyncFutureOr) {
      final action = includeTypeArguments
          ? 'invoke a constructor on'
          : 'access static members on';
      throw UnsupportedError('Cannot $action `${type.getDisplayString()}`.');
    }
    if (unwrapped.alias case final alias?) {
      if (_reference(alias.element) case final name?) {
        return includeTypeArguments
            ? '$name${_typeArguments(alias.typeArguments)}'
            : name;
      }
    }
    final target = _resolve(unwrapped.element);
    return includeTypeArguments
        ? '$target${_typeArguments(unwrapped.typeArguments)}'
        : target;
  }

  String writeElement(Element element) =>
      _formatElement(element, resolve: _resolve, unresolvable: _unresolvable)!;

  String? tryWriteElement(Element element) =>
      _formatElement(element, resolve: _reference, unresolvable: (_) => null);

  String? _formatElement(
    Element element, {
    required String? Function(Element) resolve,
    required String? Function(Element) unresolvable,
  }) {
    final base = element.baseElement;
    if (base is ConstructorElement) {
      return _formatConstructor(
        base,
        resolve: resolve,
        unresolvable: unresolvable,
      );
    }
    if (base is GetterElement && base.enclosingElement is LibraryElement) {
      return resolve(base);
    }
    if (_isStaticMember(base)) {
      return _formatStaticMember(
        base,
        resolve: resolve,
        unresolvable: unresolvable,
      );
    }
    if (_isTopLevelDeclaration(base)) {
      return resolve(base);
    }
    throw UnsupportedError(
      'Cannot write a source reference for ${base.kind.displayName} '
      '`${base.displayName}`.',
    );
  }

  String? _formatConstructor(
    ConstructorElement element, {
    required String? Function(Element) resolve,
    required String? Function(Element) unresolvable,
  }) {
    if (element.enclosingElement is EnumElement && !element.isFactory) {
      throw UnsupportedError(
        'Cannot write a source reference for generative enum constructor '
        '`${element.displayName}`.',
      );
    }
    final ctorName = element.name;
    final isUnnamed = ctorName == null || ctorName.isEmpty || ctorName == 'new';
    if (!isUnnamed && element.isPrivate && element.library != _library) {
      return unresolvable(element);
    }
    final owner = resolve(element.enclosingElement);
    if (owner == null) return null;
    return isUnnamed ? owner : '$owner.$ctorName';
  }

  String? _formatStaticMember(
    Element element, {
    required String? Function(Element) resolve,
    required String? Function(Element) unresolvable,
  }) {
    final enclosing = element.enclosingElement;
    final memberName = element.name;
    if (memberName == null ||
        memberName.isEmpty ||
        enclosing == null ||
        (enclosing is! InterfaceElement &&
            (enclosing is! ExtensionElement || enclosing.name == null))) {
      throw UnsupportedError(
        'Cannot write a source reference for ${element.kind.displayName} '
        '`${element.displayName}`.',
      );
    }
    if (element.isPrivate && element.library != _library) {
      return unresolvable(element);
    }
    final owner = resolve(enclosing);
    if (owner == null) return null;
    return '$owner.$memberName';
  }

  static bool _isStaticMember(Element element) => switch (element) {
    MethodElement(:final isStatic) => isStatic,
    FieldElement(:final isStatic, :final getter) => isStatic && getter != null,
    GetterElement(:final isStatic) => isStatic,
    _ => false,
  };

  static bool _isTopLevelDeclaration(Element element) => switch (element) {
    InterfaceElement() ||
    TypeAliasElement() ||
    TopLevelFunctionElement() => true,
    TopLevelVariableElement(:final getter) => getter != null,
    ExtensionElement(:final name) => name != null,
    _ =>
      element.kind == ElementKind.DYNAMIC || element.kind == ElementKind.NEVER,
  };

  static DartType _unwrapTypeParameterAlias(DartType type) {
    var current = type;
    while (true) {
      final alias = current.alias;
      if (alias == null) return current;
      if (alias.element.aliasedType case final TypeParameterType aliasedParam) {
        final index = alias.element.typeParameters.indexOf(
          aliasedParam.element,
        );
        if (index >= 0) {
          current = alias.typeArguments[index];
          continue;
        }
      }
      return current;
    }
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
    final target = element is TopLevelVariableElement
        ? element.getter
        : element;
    if (target == null) return null;
    if (element.name case final name?) {
      final fragment = _library.firstFragment;
      if (!_shadowedNames.contains(name) &&
          fragment.scope.lookup(name).getter == target) {
        return name;
      }
      for (final prefix in fragment.prefixes.where(_isUsablePrefix)) {
        if (prefix.scope.lookup(name).getter == target) {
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
        !_shadowedNames.contains(name) &&
        !prefix.fragments.any((f) => f.isDeferred);
  }

  String _typeArguments(List<DartType> arguments) =>
      arguments.isEmpty ? '' : '<${arguments.map(write).join(', ')}>';

  String _suffix(NullabilitySuffix suffix, {bool? nullable}) =>
      (nullable ?? suffix == NullabilitySuffix.question) ? '?' : '';

  String _record(RecordType type, {bool? nullable}) {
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
        '${_suffix(type.nullabilitySuffix, nullable: nullable)}';
  }

  String _function(FunctionType type, {bool? nullable}) {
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
        '(${parts.join(', ')})'
        '${_suffix(type.nullabilitySuffix, nullable: nullable)}';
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
