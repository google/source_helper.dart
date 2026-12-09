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

@TestOn('vm')
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';
import 'package:source_helper/source_helper.dart';
import 'package:test/test.dart';

import 'src/resolve.dart';

const _source = '''
import 'dart:async' as async;
import 'dart:collection' as c show LinkedHashMap;

import 'base.dart' show Base, GenericBase;
import 'other.dart' as o;
import 'other.dart' show Visible;

part 'part_file.dart';

typedef Local<T> = Map<String, T>;

typedef NullableLocal = int?;

typedef DynAlias = dynamic;

typedef NullAlias = Null;

typedef VoidAlias = void;

typedef NeverAlias = Never;

typedef NullableNeverAlias = Never?;

typedef FutureOrNullable = async.FutureOr<int?>;

typedef FutureOrOuterNullable = async.FutureOr<int>?;

typedef FutureOrNonNullable = async.FutureOr<int>;

typedef Box<T> = T;

typedef OuterBox<T> = Box<T>;

const localConst = 1;

int get localGetter => 2;

int localFunction(int x) => x;

set localSetterOnly(int _) {}

class Shadowed {}

class Unimported {}

mixin LocalMixin {}

extension type const LocalExtType(int value) {}

extension LocalExt on int {
  static int staticExt() => 1;
}

extension on int {
  static int unnamedStaticExt() => 1;
  int unnamedInstanceExt() => unnamedStaticExt();
}

void localScopeHost() {
  int localFn() => 1;
  localFn();
  0.unnamedInstanceExt();
  LocalHost._private();
}

class LocalHost {
  LocalHost();
  LocalHost.named();
  LocalHost._private();

  static const staticField = 1;
  static int get staticGetter => 2;
  static set staticSetterOnly(int _) {}
  static int staticMethod() => 3;
  static int _privateStatic() => 4;

  final int instanceField = 5;
  int get instanceGetter => 6;
  set instanceSetter(int _) {}
  int instanceMethod() => _privateStatic();
}

abstract class Fields<T extends num> {
  abstract int plain;
  abstract String? nullable;
  abstract Null nullType;
  abstract List<int?> typeArgument;
  abstract T typeParameter;
  abstract T? nullableTypeParameter;
  abstract dynamic dynamicType;
  abstract Never neverType;
  abstract Never? nullableNeverType;
  abstract void Function() voidReturn;
  abstract async.Completer<int>? prefixed;
  abstract c.LinkedHashMap<String, async.Completer<T>> nestedPrefixed;
  abstract o.Other<int> prefixedLocalLibrary;
  abstract o.Shadowed shadowedByLocal;
  abstract PartClass partType;
  abstract o.Other<PartClass> prefixedWithPartArg;
  abstract Visible shownWithoutPrefix;
  abstract Local<int> nonNullableAlias;
  abstract Local<int>? localAlias;
  abstract NullableLocal nullableAlias;
  abstract DynAlias dynAlias;
  abstract NullAlias nullAlias;
  abstract VoidAlias Function() voidAliasReturn;
  abstract NeverAlias neverAlias;
  abstract NullableNeverAlias nullableNeverAlias;
  abstract async.FutureOr<int?> futureOrNullable;
  abstract async.FutureOr<int>? futureOrOuterNullable;
  abstract async.FutureOr<int> futureOrNonNullable;
  abstract FutureOrNullable futureOrNullableAlias;
  abstract FutureOrOuterNullable futureOrOuterNullableAlias;
  abstract FutureOrNonNullable futureOrNonNullableAlias;
  abstract Box<int?> nullableArgAlias;
  abstract Box<int>? nullableForwardingAlias;
  abstract OuterBox<o.Other<int>>? chainedIdentityAlias;
  abstract o.OtherAlias? prefixedAlias;
  abstract o.NullableOtherAlias nullableOtherAlias;
  abstract o.GenericEnum<Object>? prefixedGenericEnum;
  abstract o.HiddenEnumAlias? hiddenEnumAlias;
  abstract Box<o.HiddenEnumAlias>? identityHiddenEnumAlias;
  abstract (int, {String name})? record;
  abstract (o.Other<int>,) singlePositionalRecord;
  abstract ({int a, String? b}) namedRecord;
  abstract void Function(int, {required String name, o.Other<int>? other})?
  namedParameters;
  abstract T Function<S, U extends T>(S, U, [int, String?]) genericFunction;
}

class Sub extends Base {}

class GenericSub<T, S> extends GenericBase<S> {}

class PrefixCollisionSub extends GenericBase<o.Other<int>> {}

class LocalCollisionSub extends GenericBase<Shadowed> {}

class AliasRecordCollisionSub extends GenericBase<Local<o.Other<int>>> {}
''';

const _part = '''
part of 'fixture.dart';

class PartClass {}
''';

const _other = '''
const otherConst = 1;

int get otherGetter => 2;

int otherFunction(int x) => x;

class Other<T> {
  Other();
  Other.named();
  // ignore: unused_element
  Other._private();

  static const staticField = 1;
  static int get staticGetter => 2;
  static set staticSetterOnly(int _) {}
  static int staticMethod() => 3;
  // ignore: unused_element
  static int _privateStatic() => 4;
  // ignore: unused_field
  static const _privateField = 5;
  // ignore: unused_element
  static int get _privateGetter => 6;
}

class Visible {}

class Shadowed {}

mixin OtherMixin {}

extension type const OtherExtType(int value) {}

extension OtherNamedExt on int {
  static int staticExt() => 1;
}

extension WildcardExt on int {
  int get wildcardValue => this;
}

class _PrivateArg {}

enum GenericEnum<T> {
  intVal<int>(),
  privateVal<_PrivateArg>();

  const GenericEnum();

  factory GenericEnum.fromIndex(int i) => values[i] as GenericEnum<T>;
}

enum _HiddenEnum { one, two }

typedef HiddenEnumAlias = _HiddenEnum;

typedef OtherAlias = List<Other<int>>;

typedef NullableOtherAlias = Other<int>?;
''';

const _base = '''
typedef Ints = List<int>;

typedef _PrivateInts = List<int>;

typedef _Nested<A, B> = A Function<S>(B, S);

class Unimported {}

class _PrivateBaseClass {}

class localSetterOnly {}

class Base {
  Ints? inherited;
  _PrivateInts? privateAliasField;
  Unimported? unimportedField;
  // ignore: library_private_types_in_public_api
  _PrivateBaseClass? privateField;
  localSetterOnly? setterShadowedField;
  late void Function<custom>(custom, Unimported) unimportedFn;
}

class GenericBase<T> {
  late T Function<S extends T>(S) bounded;
  late T Function<S>(S) unbounded;
  late T Function<S, S1>(S, S1) siblingCollision;
  late T Function<S>(_Nested<S, T>) nested;
  late void Function<o>(o, T) prefixCollision;
  late T Function<Shadowed>(Shadowed) localClassCollision;
  late void Function<Local, o>((Local, T)) aliasRecordCollision;
}
''';

void main() {
  late LibraryElement library;
  late LibraryElement otherLibrary;
  late LibraryElement baseLibrary;
  late ExecutableElement localFunctionElement;

  setUpAll(() async {
    final result = await resolveSource(
      _source,
      extraFiles: {
        'part_file.dart': _part,
        'other.dart': _other,
        'base.dart': _base,
      },
    );
    library = result.element;
    otherLibrary = library.firstFragment.importedLibraries.singleWhere(
      (l) => l.getClass('Other') != null,
    );
    baseLibrary = library.firstFragment.importedLibraries.singleWhere(
      (l) => l.getClass('Base') != null,
    );
    final host = result.units.first.unit.declarations
        .whereType<FunctionDeclaration>()
        .singleWhere((d) => d.name.lexeme == 'localScopeHost');
    final body = host.functionExpression.body as BlockFunctionBody;
    final statement = body.block.statements
        .whereType<FunctionDeclarationStatement>()
        .single;
    localFunctionElement =
        statement.functionDeclaration.declaredFragment!.element;
  });

  String fieldCode(String name, {bool? nullable}) => typeToSource(
    library.cls('Fields').field(name).type,
    library: library,
    nullable: nullable,
  );

  group('typeToSource', () {
    for (final MapEntry(key: name, value: expected) in {
      'plain': 'int',
      'nullable': 'String?',
      'typeArgument': 'List<int?>',
      'typeParameter': 'T',
      'nullableTypeParameter': 'T?',
      'dynamicType': 'dynamic',
      'neverType': 'Never',
      'nullableNeverType': 'Never?',
      'voidReturn': 'void Function()',
      'prefixed': 'async.Completer<int>?',
      'nestedPrefixed': 'c.LinkedHashMap<String, async.Completer<T>>',
      'prefixedLocalLibrary': 'o.Other<int>',
      'shadowedByLocal': 'o.Shadowed',
      'partType': 'PartClass',
      'prefixedWithPartArg': 'o.Other<PartClass>',
      'shownWithoutPrefix': 'Visible',
      'nonNullableAlias': 'Local<int>',
      'localAlias': 'Local<int>?',
      'nullableAlias': 'NullableLocal',
      'nullableArgAlias': 'Box<int?>',
      'nullableForwardingAlias': 'Box<int>?',
      'prefixedAlias': 'o.OtherAlias?',
      'record': '(int, {String name})?',
      'singlePositionalRecord': '(o.Other<int>,)',
      'namedRecord': '({int a, String? b})',
      'namedParameters':
          'void Function(int, {required String name, o.Other<int>? other})?',
      'genericFunction': 'T Function<S, U extends T>(S, U, [int, String?])',
    }.entries) {
      test('$name is `$expected`', () {
        expect(fieldCode(name), expected);
      });
    }

    test('an alias that is not imported is written as the aliased type', () {
      final inherited = library
          .cls('Sub')
          .supertype!
          .element
          .getField('inherited')!;
      expect(inherited.type.alias, isNotNull);
      expect(typeToSource(inherited.type, library: library), 'List<int>?');
    });

    test('a private alias from another library is expanded', () {
      final inherited = library
          .cls('Sub')
          .supertype!
          .element
          .getField('privateAliasField')!;
      expect(inherited.type.alias, isNotNull);
      expect(typeToSource(inherited.type, library: library), 'List<int>?');
    });

    test(
      'an unimported class throws by default even when a local class has the '
      'same name, and delegates to onUnresolvable when provided',
      () {
        final unimported = library
            .cls('Sub')
            .supertype!
            .element
            .getField('unimportedField')!;
        expect(
          () => typeToSource(unimported.type, library: library),
          throwsA(
            isA<UnsupportedError>().having(
              (e) => e.message,
              'message',
              allOf(contains('`Unimported`'), contains('base.dart')),
            ),
          ),
        );

        final seen = <Element>[];
        expect(
          typeToSource(
            unimported.type,
            library: library,
            onUnresolvable: (e) {
              seen.add(e);
              return 'custom.${e.name}';
            },
          ),
          'custom.Unimported?',
        );
        expect(seen, [unimported.type.element]);
      },
    );

    test('onUnresolvable is called once per element and avoids FunctionType '
        'prefix shadowing', () {
      final unimportedFn = library
          .cls('Sub')
          .supertype!
          .element
          .getField('unimportedFn')!;
      var callCount = 0;
      expect(
        typeToSource(
          unimportedFn.type,
          library: library,
          onUnresolvable: (e) {
            callCount++;
            return 'custom.${e.name}';
          },
        ),
        'void Function<custom1>(custom1, custom.Unimported)',
      );
      expect(callCount, 1);
    });

    test('the result depends on the library it is written for', () {
      final other = library.firstFragment.importedLibraries.singleWhere(
        (l) => l.getClass('Other') != null,
      );
      final type = library.cls('Fields').field('prefixedAlias').type;
      expect(typeToSource(type, library: other), 'OtherAlias?');
    });

    test('generic FunctionType alpha-renames colliding type parameters', () {
      final subSuper = library.cls('GenericSub').supertype!;
      expect(
        typeToSource(
          subSuper.getGetter('bounded')!.returnType,
          library: library,
        ),
        'S Function<S1 extends S>(S1)',
      );
      expect(
        typeToSource(
          subSuper.getGetter('unbounded')!.returnType,
          library: library,
        ),
        'S Function<S1>(S1)',
      );
      expect(
        typeToSource(
          subSuper.getGetter('siblingCollision')!.returnType,
          library: library,
        ),
        'S Function<S2, S1>(S2, S1)',
      );
      expect(
        typeToSource(
          subSuper.getGetter('nested')!.returnType,
          library: library,
        ),
        'S Function<S1>(S1 Function<S2>(S, S2))',
      );
    });

    test('generic FunctionType avoids shadowing prefixes and types', () {
      final prefixSuper = library.cls('PrefixCollisionSub').supertype!;
      expect(
        typeToSource(
          prefixSuper.getGetter('prefixCollision')!.returnType,
          library: library,
        ),
        'void Function<o1>(o1, o.Other<int>)',
      );

      final localSuper = library.cls('LocalCollisionSub').supertype!;
      expect(
        typeToSource(
          localSuper.getGetter('localClassCollision')!.returnType,
          library: library,
        ),
        'Shadowed Function<Shadowed1>(Shadowed1)',
      );

      final aliasRecordSuper = library
          .cls('AliasRecordCollisionSub')
          .supertype!;
      expect(
        typeToSource(
          aliasRecordSuper.getGetter('aliasRecordCollision')!.returnType,
          library: library,
        ),
        'void Function<Local1, o1>((Local1, Local<o.Other<int>>))',
      );
    });

    test('skips deferred and wildcard import prefixes', () async {
      final libWithFallback = (await resolveSource(
        '''
import 'other.dart' deferred as d hide OtherNamedExt, WildcardExt;
import 'other.dart' as _;
import 'other.dart' as o;

Future<Object> useDeferred() async {
  await d.loadLibrary();
  return d.Other<int>();
}

final useWildcard = 1.wildcardValue;

abstract class C {
  abstract o.Other<int> other;
  abstract o.OtherAlias? alias;
}
''',
        extraFiles: {'other.dart': _other},
      )).element;
      expect(
        typeToSource(
          libWithFallback.cls('C').field('other').type,
          library: libWithFallback,
        ),
        'o.Other<int>',
      );
      expect(
        typeToSource(
          libWithFallback.cls('C').field('alias').type,
          library: libWithFallback,
        ),
        'o.OtherAlias?',
      );

      final libDeferredOnly = (await resolveSource(
        '''
import 'other.dart' deferred as d hide OtherNamedExt, WildcardExt;
import 'other.dart' as _;

Future<Object> useDeferred() async {
  await d.loadLibrary();
  return d.Other<int>();
}

final useWildcard = 1.wildcardValue;
''',
        extraFiles: {'other.dart': _other},
      )).element;
      expect(
        () => typeToSource(
          libWithFallback.cls('C').field('other').type,
          library: libDeferredOnly,
        ),
        throwsUnsupportedError,
      );
      expect(
        typeToSource(
          libWithFallback.cls('C').field('other').type,
          library: libDeferredOnly,
          onUnresolvable: (e) => e.name!,
        ),
        'Other<int>',
      );
      expect(
        typeToSource(
          libWithFallback.cls('C').field('alias').type,
          library: libDeferredOnly,
          onUnresolvable: (e) => e.name!,
        ),
        'List<Other<int>>?',
      );
      final otherClass = libWithFallback.cls('C').field('other').type.element!;
      expect(elementToSource(otherClass, library: libWithFallback), 'o.Other');
      expect(tryElementToSource(otherClass, library: libDeferredOnly), isNull);
      expect(
        () => elementToSource(otherClass, library: libDeferredOnly),
        throwsUnsupportedError,
      );
    });

    test(
      'qualifies dart:core types including dynamic and Never when prefixed',
      () async {
        final coreLib = (await resolveSource('''
import 'dart:core' as core;

class CoreFnBase<T> {
  late T Function<core>(core) fn;
}

class CoreFnSub extends CoreFnBase<core.dynamic> {}

abstract class C {
  abstract core.int number;
  abstract core.Null nullType;
  abstract core.Function fnType;
  abstract core.dynamic dynType;
  abstract core.Never neverType;
  abstract core.Never? nullableNever;
  abstract void Function() voidFn;
}
''')).element;

        String coreField(String name) =>
            typeToSource(coreLib.cls('C').field(name).type, library: coreLib);

        expect(coreField('number'), 'core.int');
        expect(coreField('nullType'), 'core.Null');
        expect(coreField('fnType'), 'core.Function');
        expect(coreField('dynType'), 'core.dynamic');
        expect(coreField('neverType'), 'core.Never');
        expect(coreField('nullableNever'), 'core.Never?');
        expect(coreField('voidFn'), 'void Function()');
        expect(
          typeToSource(
            coreLib.cls('CoreFnSub').supertype!.getGetter('fn')!.returnType,
            library: coreLib,
          ),
          'core.dynamic Function<core1>(core1)',
        );
      },
    );

    test('throws by default and calls onUnresolvable when dynamic or Never is '
        'hidden from dart:core', () async {
      final hiddenLib = (await resolveSource('''
import 'dart:core' hide dynamic, Never;
''')).element;
      expect(
        () => typeToSource(
          library.cls('Fields').field('dynamicType').type,
          library: hiddenLib,
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('`dynamic`'),
          ),
        ),
      );
      expect(
        () => typeToSource(
          library.cls('Fields').field('nullableNeverType').type,
          library: hiddenLib,
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('`Never`'),
          ),
        ),
      );
      expect(
        typeToSource(
          library.cls('Fields').field('dynamicType').type,
          library: hiddenLib,
          onUnresolvable: (e) => e.name!,
        ),
        'dynamic',
      );
      expect(
        typeToSource(
          library.cls('Fields').field('nullableNeverType').type,
          library: hiddenLib,
          onUnresolvable: (e) => e.name!,
        ),
        'Never?',
      );
      expect(
        () => typeToSource(
          library.cls('Fields').field('dynamicType').type,
          library: hiddenLib,
          onUnresolvable: (e) => throwUnresolvableElement(e, hiddenLib),
        ),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Cannot refer to `dynamic`'),
              contains('Add an import for `dynamic`.'),
            ),
          ),
        ),
      );
    });

    test('throws UnsupportedError for InvalidType', () async {
      final invalidLib = (await resolveSource('''
abstract class Bad {
  abstract NoSuchType field;
}
''', allowDiagnostics: true)).element;
      final badType = invalidLib.cls('Bad').field('field').type;
      expect(
        () => typeToSource(badType, library: invalidLib),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('InvalidType'),
          ),
        ),
      );
      expect(
        () => typeToSource(
          badType,
          library: invalidLib,
          onUnresolvable: (e) => e.name!,
        ),
        throwsUnsupportedError,
      );
    });

    group('nullable override', () {
      for (final MapEntry(key: name, value: expected) in {
        'plain': 'int?',
        'nullable': 'String?',
        'nullType': 'Null',
        'typeArgument': 'List<int?>?',
        'typeParameter': 'T?',
        'nullableTypeParameter': 'T?',
        'dynamicType': 'dynamic',
        'neverType': 'Never?',
        'nullableNeverType': 'Never?',
        'voidReturn': 'void Function()?',
        'prefixed': 'async.Completer<int>?',
        'nonNullableAlias': 'Local<int>?',
        'localAlias': 'Local<int>?',
        'nullableAlias': 'NullableLocal',
        'nullAlias': 'NullAlias',
        'futureOrNullable': 'async.FutureOr<int?>',
        'futureOrOuterNullable': 'async.FutureOr<int>?',
        'futureOrNonNullable': 'async.FutureOr<int>?',
        'futureOrNullableAlias': 'FutureOrNullable',
        'futureOrOuterNullableAlias': 'FutureOrOuterNullable',
        'futureOrNonNullableAlias': 'FutureOrNonNullable?',
        'nullableArgAlias': 'Box<int?>',
        'nullableForwardingAlias': 'Box<int>?',
        'prefixedAlias': 'o.OtherAlias?',
        'record': '(int, {String name})?',
        'singlePositionalRecord': '(o.Other<int>,)?',
      }.entries) {
        test('nullable: true on $name is `$expected`', () {
          expect(fieldCode(name, nullable: true), expected);
        });
      }

      test('nullable overrides on dynamic, void, and Never aliases', () {
        // Older analyzer versions drop `DartType.alias` on singleton
        // `dynamic`, `void`, and `Never` types; assert alias preservation when
        // analyzer exposes it and underlying type rendering otherwise.
        final fields = library.cls('Fields');
        final voidType =
            (fields.field('voidReturn').type as FunctionType).returnType;
        final voidAliasType =
            (fields.field('voidAliasReturn').type as FunctionType).returnType;
        final dynAliasType = fields.field('dynAlias').type;
        final neverAliasType = fields.field('neverAlias').type;
        final nullableNeverAliasType = fields.field('nullableNeverAlias').type;

        expect(
          typeToSource(voidType, library: library, nullable: true),
          'void',
        );
        expect(
          typeToSource(voidType, library: library, nullable: false),
          'void',
        );
        expect(
          typeToSource(voidAliasType, library: library, nullable: true),
          _ifAliased(voidAliasType, 'VoidAlias', 'void'),
        );
        expect(
          typeToSource(voidAliasType, library: library, nullable: false),
          _ifAliased(voidAliasType, 'VoidAlias', 'void'),
        );
        expect(
          typeToSource(dynAliasType, library: library, nullable: true),
          _ifAliased(dynAliasType, 'DynAlias', 'dynamic'),
        );
        expect(
          typeToSource(dynAliasType, library: library, nullable: false),
          _ifAliased(dynAliasType, 'DynAlias', 'dynamic'),
        );
        expect(
          typeToSource(neverAliasType, library: library, nullable: true),
          _ifAliased(neverAliasType, 'NeverAlias?', 'Never?'),
        );
        expect(
          typeToSource(neverAliasType, library: library, nullable: false),
          _ifAliased(neverAliasType, 'NeverAlias', 'Never'),
        );
        expect(
          typeToSource(
            nullableNeverAliasType,
            library: library,
            nullable: true,
          ),
          _ifAliased(nullableNeverAliasType, 'NullableNeverAlias', 'Never?'),
        );
        expect(
          typeToSource(
            nullableNeverAliasType,
            library: library,
            nullable: false,
          ),
          'Never',
        );
      });

      for (final MapEntry(key: name, value: expected) in {
        'plain': 'int',
        'nullable': 'String',
        'nullType': 'Null',
        'typeArgument': 'List<int?>',
        'typeParameter': 'T',
        'nullableTypeParameter': 'T',
        'dynamicType': 'dynamic',
        'neverType': 'Never',
        'nullableNeverType': 'Never',
        'voidReturn': 'void Function()',
        'prefixed': 'async.Completer<int>',
        'nonNullableAlias': 'Local<int>',
        'localAlias': 'Local<int>',
        'nullableAlias': 'int',
        'nullAlias': 'NullAlias',
        'futureOrNullable': 'async.FutureOr<int?>',
        'futureOrOuterNullable': 'async.FutureOr<int>',
        'futureOrNonNullable': 'async.FutureOr<int>',
        'futureOrNullableAlias': 'FutureOrNullable',
        'futureOrOuterNullableAlias': 'async.FutureOr<int>',
        'futureOrNonNullableAlias': 'FutureOrNonNullable',
        'nullableArgAlias': 'int',
        'nullableForwardingAlias': 'Box<int>',
        'prefixedAlias': 'o.OtherAlias',
        'nullableOtherAlias': 'o.Other<int>',
        'record': '(int, {String name})',
        'namedParameters':
            'void Function(int, {required String name, o.Other<int>? other})',
      }.entries) {
        test('nullable: false on $name is `$expected`', () {
          expect(fieldCode(name, nullable: false), expected);
        });
      }
    });
  });

  group('elementToSource and tryElementToSource', () {
    test(
      'resolves local, part, shown, and prefixed top-level declarations',
      () {
        final localHost = library.cls('LocalHost');
        final partClass = library.cls('PartClass');
        final otherClass = otherLibrary.cls('Other');
        final visibleClass = otherLibrary.cls('Visible');
        final shadowedClass = otherLibrary.cls('Shadowed');
        final otherEnum = otherLibrary.enums.singleWhere(
          (e) => e.name == 'GenericEnum',
        );
        final localMixin = library.mixins.singleWhere(
          (m) => m.name == 'LocalMixin',
        );
        final otherMixin = otherLibrary.mixins.singleWhere(
          (m) => m.name == 'OtherMixin',
        );
        final localExtType = library.extensionTypes.singleWhere(
          (e) => e.name == 'LocalExtType',
        );
        final otherExtType = otherLibrary.extensionTypes.singleWhere(
          (e) => e.name == 'OtherExtType',
        );
        final localExt = library.extensions.singleWhere(
          (e) => e.name == 'LocalExt',
        );
        final otherExt = otherLibrary.extensions.singleWhere(
          (e) => e.name == 'OtherNamedExt',
        );
        final localAlias = library.typeAliases.singleWhere(
          (a) => a.name == 'Local',
        );
        final otherAlias = otherLibrary.typeAliases.singleWhere(
          (a) => a.name == 'OtherAlias',
        );
        final localFn = library.topLevelFunctions.singleWhere(
          (f) => f.name == 'localFunction',
        );
        final otherFn = otherLibrary.topLevelFunctions.singleWhere(
          (f) => f.name == 'otherFunction',
        );
        final localVar = library.topLevelVariables.singleWhere(
          (v) => v.name == 'localConst',
        );
        final otherVar = otherLibrary.topLevelVariables.singleWhere(
          (v) => v.name == 'otherConst',
        );
        final localGet = library.getters.singleWhere(
          (g) => g.name == 'localGetter',
        );
        final otherGet = otherLibrary.getters.singleWhere(
          (g) => g.name == 'otherGetter',
        );
        final dynEl = library.cls('Fields').field('dynamicType').type.element!;
        final neverEl = library.cls('Fields').field('neverType').type.element!;

        final cases = <Element, String>{
          localHost: 'LocalHost',
          partClass: 'PartClass',
          otherClass: 'o.Other',
          visibleClass: 'Visible',
          shadowedClass: 'o.Shadowed',
          otherEnum: 'o.GenericEnum',
          localMixin: 'LocalMixin',
          otherMixin: 'o.OtherMixin',
          localExtType: 'LocalExtType',
          otherExtType: 'o.OtherExtType',
          localExt: 'LocalExt',
          otherExt: 'o.OtherNamedExt',
          localAlias: 'Local',
          otherAlias: 'o.OtherAlias',
          localFn: 'localFunction',
          otherFn: 'o.otherFunction',
          localVar: 'localConst',
          otherVar: 'o.otherConst',
          localGet: 'localGetter',
          otherGet: 'o.otherGetter',
          dynEl: 'dynamic',
          neverEl: 'Never',
        };
        for (final MapEntry(key: el, value: expected) in cases.entries) {
          expect(elementToSource(el, library: library), expected);
          expect(tryElementToSource(el, library: library), expected);
        }
      },
    );

    test('resolves constructors and static members including enum values', () {
      final localHost = library.cls('LocalHost');
      final otherClass = otherLibrary.cls('Other');
      final otherEnum = otherLibrary.enums.singleWhere(
        (e) => e.name == 'GenericEnum',
      );
      final localExt = library.extensions.singleWhere(
        (e) => e.name == 'LocalExt',
      );
      final otherExt = otherLibrary.extensions.singleWhere(
        (e) => e.name == 'OtherNamedExt',
      );
      final substitutedCtor =
          (library.cls('Fields').field('prefixedLocalLibrary').type
                  as InterfaceType)
              .constructors
              .singleWhere((c) => c.name == 'named');

      final cases = <Element, String>{
        localHost.unnamedConstructor!: 'LocalHost',
        localHost.getNamedConstructor('named')!: 'LocalHost.named',
        localHost.getNamedConstructor('_private')!: 'LocalHost._private',
        localHost.getField('staticField')!: 'LocalHost.staticField',
        localHost.getGetter('staticGetter')!: 'LocalHost.staticGetter',
        localHost.getMethod('staticMethod')!: 'LocalHost.staticMethod',
        localHost.getMethod('_privateStatic')!: 'LocalHost._privateStatic',
        localExt.getMethod('staticExt')!: 'LocalExt.staticExt',
        otherClass.unnamedConstructor!: 'o.Other',
        otherClass.getNamedConstructor('named')!: 'o.Other.named',
        substitutedCtor: 'o.Other.named',
        otherClass.getField('staticField')!: 'o.Other.staticField',
        otherClass.getGetter('staticGetter')!: 'o.Other.staticGetter',
        otherClass.getMethod('staticMethod')!: 'o.Other.staticMethod',
        otherEnum.getField('intVal')!: 'o.GenericEnum.intVal',
        otherEnum.getNamedConstructor('fromIndex')!: 'o.GenericEnum.fromIndex',
        otherExt.getMethod('staticExt')!: 'o.OtherNamedExt.staticExt',
      };
      for (final MapEntry(key: el, value: expected) in cases.entries) {
        expect(elementToSource(el, library: library), expected);
        expect(tryElementToSource(el, library: library), expected);
      }
    });

    test(
      'treats unimported and cross-library private elements as unresolvable',
      () {
        final unimported = baseLibrary.cls('Unimported');
        final otherClass = otherLibrary.cls('Other');
        final privateCtor = otherClass.getNamedConstructor('_private')!;
        final privateMethod = otherClass.getMethod('_privateStatic')!;
        final privateField = otherClass.getField('_privateField')!;
        final privateGetter = otherClass.getGetter('_privateGetter')!;

        for (final el in [
          unimported,
          unimported.unnamedConstructor!,
          privateCtor,
          privateMethod,
          privateField,
          privateGetter,
        ]) {
          expect(
            () => elementToSource(el, library: library),
            throwsUnsupportedError,
          );
          expect(tryElementToSource(el, library: library), isNull);
          expect(
            elementToSource(
              el,
              library: library,
              onUnresolvable: (e) => 'fallback.${e.displayName}',
            ),
            contains('fallback.'),
          );
        }
      },
    );

    test('throws UnsupportedError for unsupported element kinds', () {
      final localHost = library.cls('LocalHost');
      final unnamedExt = library.extensions.singleWhere((e) => e.name == null);
      final localSetter = library.setters.singleWhere(
        (s) => s.name == 'localSetterOnly',
      );
      final syntheticTopLevelSetterVar = library.topLevelVariables.singleWhere(
        (v) => v.name == 'localSetterOnly',
      );
      final syntheticStaticSetterField = localHost.getField(
        'staticSetterOnly',
      )!;
      final otherEnum = otherLibrary.enums.singleWhere(
        (e) => e.name == 'GenericEnum',
      );
      final typeParam = library.cls('Fields').typeParameters.single;

      for (final el in <Element>[
        localHost.getField('instanceField')!,
        localHost.getGetter('instanceGetter')!,
        localHost.getSetter('instanceSetter')!,
        localHost.getMethod('instanceMethod')!,
        localSetter,
        syntheticTopLevelSetterVar,
        syntheticStaticSetterField,
        otherEnum.unnamedConstructor!,
        localFunctionElement,
        unnamedExt,
        unnamedExt.getMethod('unnamedStaticExt')!,
        typeParam,
        library,
      ]) {
        expect(
          () => elementToSource(el, library: library),
          throwsUnsupportedError,
        );
        expect(
          () => tryElementToSource(el, library: library),
          throwsUnsupportedError,
        );
      }
    });
  });

  group('staticTargetToSource and constructorTargetToSource', () {
    test('formats static targets without type args or outer `?`', () {
      final fields = library.cls('Fields');
      expect(
        staticTargetToSource(fields.field('prefixed').type, library: library),
        'async.Completer',
      );
      expect(
        staticTargetToSource(
          fields.field('chainedIdentityAlias').type,
          library: library,
        ),
        'o.Other',
      );
      expect(
        staticTargetToSource(
          fields.field('prefixedAlias').type,
          library: library,
        ),
        'o.OtherAlias',
      );
      expect(
        staticTargetToSource(
          fields.field('nullableOtherAlias').type,
          library: library,
        ),
        'o.NullableOtherAlias',
      );
      expect(
        staticTargetToSource(
          fields.field('hiddenEnumAlias').type,
          library: library,
        ),
        'o.HiddenEnumAlias',
      );
      expect(
        staticTargetToSource(
          fields.field('identityHiddenEnumAlias').type,
          library: library,
        ),
        'o.HiddenEnumAlias',
      );

      // Generic enum whose type argument is private to `other.dart`:
      // staticTargetToSource does not inspect or resolve type arguments.
      final genericEnum = otherLibrary.enums.singleWhere(
        (e) => e.name == 'GenericEnum',
      );
      final privateValType = genericEnum.getField('privateVal')!.type;
      expect(
        staticTargetToSource(privateValType, library: library),
        'o.GenericEnum',
      );

      // Unimported alias falls through to underlying InterfaceElement.
      final inherited = library
          .cls('Sub')
          .supertype!
          .element
          .getField('inherited')!
          .type;
      expect(staticTargetToSource(inherited, library: library), 'List');
    });

    test(
      'formats constructor targets keeping type args and dropping outer `?`',
      () {
        final fields = library.cls('Fields');
        expect(
          constructorTargetToSource(
            fields.field('prefixed').type,
            library: library,
          ),
          'async.Completer<int>',
        );
        expect(
          constructorTargetToSource(
            fields.field('chainedIdentityAlias').type,
            library: library,
          ),
          'o.Other<int>',
        );
        expect(
          constructorTargetToSource(
            fields.field('prefixedAlias').type,
            library: library,
          ),
          'o.OtherAlias',
        );
        expect(
          constructorTargetToSource(
            fields.field('nullableOtherAlias').type,
            library: library,
          ),
          'o.NullableOtherAlias',
        );
        expect(
          constructorTargetToSource(
            fields.field('localAlias').type,
            library: library,
          ),
          'Local<int>',
        );
        final inherited = library
            .cls('Sub')
            .supertype!
            .element
            .getField('inherited')!
            .type;
        expect(
          constructorTargetToSource(inherited, library: library),
          'List<int>',
        );
      },
    );

    test(
      'throws UnsupportedError for non-InterfaceType and FutureOr targets',
      () {
        final fields = library.cls('Fields');
        for (final name in [
          'typeParameter',
          'dynamicType',
          'neverType',
          'voidReturn',
          'record',
          'futureOrNonNullable',
          'futureOrNullable',
          'futureOrNonNullableAlias',
        ]) {
          final type = fields.field(name).type;
          expect(
            () => staticTargetToSource(type, library: library),
            throwsUnsupportedError,
          );
          expect(
            () => constructorTargetToSource(type, library: library),
            throwsUnsupportedError,
          );
        }
      },
    );
  });

  group('throwUnresolvableElement', () {
    test('reports missing import, shadowed name, and private declaration', () {
      final subSuper = library.cls('Sub').supertype!.element;
      final unimportedType = subSuper.getField('unimportedField')!.type;
      final privateType = subSuper.getField('privateField')!.type;
      final setterShadowedType = subSuper.getField('setterShadowedField')!.type;
      final otherPrivateCtor = otherLibrary
          .cls('Other')
          .getNamedConstructor('_private')!;

      // Unimported class with same-named local class -> prefixed import hint.
      expect(
        () => typeToSource(
          unimportedType,
          library: library,
          onUnresolvable: (e) => throwUnresolvableElement(e, library),
        ),
        throwsA(
          isA<InvalidGenerationSourceError>()
              .having(
                (e) => e.message,
                'message',
                allOf(
                  contains('Cannot refer to `Unimported`'),
                  contains('Add a prefixed import for `Unimported`.'),
                ),
              )
              .having((e) => e.element, 'element', unimportedType.element),
        ),
      );

      // Unimported class shadowed by local setter -> prefixed import hint.
      expect(
        () => staticTargetToSource(
          setterShadowedType,
          library: library,
          onUnresolvable: (e) => throwUnresolvableElement(e, library),
        ),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            contains('Add a prefixed import for `localSetterOnly`.'),
          ),
        ),
      );

      // Unimported class with no local collision -> missing import hint.
      final unimportedNoCollision = baseLibrary.cls('Base');
      expect(
        () => elementToSource(
          unimportedNoCollision,
          library: otherLibrary,
          onUnresolvable: (e) => throwUnresolvableElement(e, otherLibrary),
        ),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Cannot refer to `Base`'),
              contains('Add an import for `Base`.'),
            ),
          ),
        ),
      );

      // Private class from another library -> private hint.
      expect(
        () => constructorTargetToSource(
          privateType,
          library: library,
          onUnresolvable: (e) => throwUnresolvableElement(e, library),
        ),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            contains(
              '`_PrivateBaseClass` is private to its declaring library.',
            ),
          ),
        ),
      );

      // Private constructor from another library -> private hint.
      expect(
        () => elementToSource(
          otherPrivateCtor,
          library: library,
          onUnresolvable: (e) => throwUnresolvableElement(e, library),
        ),
        throwsA(
          isA<InvalidGenerationSourceError>().having(
            (e) => e.message,
            'message',
            contains('`Other._private` is private to its declaring library.'),
          ),
        ),
      );
    });
  });
}

String _ifAliased(DartType type, String aliased, String fallback) =>
    type.alias != null ? aliased : fallback;
