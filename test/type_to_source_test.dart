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

import 'package:analyzer/dart/element/element.dart';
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

typedef Box<T> = T;

class Shadowed {}

class Unimported {}

abstract class Fields<T extends num> {
  abstract int plain;
  abstract String? nullable;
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
  abstract Box<int?> nullableArgAlias;
  abstract Box<int>? nullableForwardingAlias;
  abstract o.OtherAlias? prefixedAlias;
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
class Other<T> {}

class Visible {}

class Shadowed {}

extension WildcardExt on int {
  int get wildcardValue => this;
}

typedef OtherAlias = List<Other<int>>;
''';

const _base = '''
typedef Ints = List<int>;

typedef _PrivateInts = List<int>;

typedef _Nested<A, B> = A Function<S>(B, S);

class Unimported {}

class Base {
  Ints? inherited;
  _PrivateInts? privateAliasField;
  Unimported? unimportedField;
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

  setUpAll(() async {
    library = (await resolveSource(
      _source,
      extraFiles: {
        'part_file.dart': _part,
        'other.dart': _other,
        'base.dart': _base,
      },
    )).element;
  });

  String fieldCode(String name) =>
      typeToSource(library.cls('Fields').field(name).type, library: library);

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
import 'other.dart' deferred as d hide WildcardExt;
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
import 'other.dart' deferred as d hide WildcardExt;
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
  });
}
