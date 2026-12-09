## 1.6.0-wip

- Add `bool? nullable` to `typeToSource` for alias-preserving nullable and
  non-nullable rendering.
- Add `elementToSource` and `tryElementToSource` for library-scoped source
  references to top-level declarations, constructors, and static members
  (including prefixed functions, constants, and enum values).
- Add `staticTargetToSource` and `constructorTargetToSource` for `DartType`
  static member and constructor targets, unwrapping type-parameter aliases.
- Add `throwUnresolvableElement` to throw an actionable
  `InvalidGenerationSourceError` from `onUnresolvable`.
- Add optional `library` and `onUnresolvable` parameters to
  `typeParameterListCode` for library-scoped generic bounds.

## 1.5.0

- Add `typeToSource`, which returns Dart source for a `DartType` that is valid in
  a given library: it adds import prefixes, writes a type alias by name only when
  the library can refer to it, and throws `UnsupportedError` (or calls
  `onUnresolvable`) for unresolvable declarations.

## 1.4.0

- Require `analyzer: '>=10.1.0 <15.0.0'` and `source_gen: ^4.1.2`.
- Add `DartType.toStringNonNullable()` and `DartType.enumConstants` to
  `DartTypeExtension`.
- Add class-model helpers shared by code generators:
  - `createSortedFieldSet`, `InheritedMemberScope`, `fieldOverrideChain` and
    `firstAnnotationOnProperty` for the field set of a class and its
    supertypes.
  - `constructorByName`, `planConstruction` with `ConstructorPlan`, and
    `typeParameterListCode` for constructor invocations.
  - `ExecutableElementExtension.qualifiedName` for invocation targets.

## 1.3.13

- Require `analyzer: '>=9.0.0 <15.0.0'`

## 1.3.12

- Require `analyzer: '>=9.0.0 <14.0.0'`

## 1.3.11

- Require `analyzer: '>=9.0.0 <13.0.0'`

## 1.3.10

- Require `analyzer: '>=9.0.0 <11.0.0'`

## 1.3.9

- Require `analyzer: ^9.0.0`
- Require `sdk: ^3.9.0`
- Require `source_gen: ^4.1.1`

## 1.3.8

- Require `analyzer: ^7.4.0`
- Require `source_gen: >3.1.0 <5.0.0`
- Require `sdk: ^3.7.0`

## 1.3.7

- Required `analyzer: '>=7.3.0 <9.0.0'`.

## 1.3.6

- Require `analyzer: ^7.3.0`
- Require `source_gen: >=2.0.0 <4.0.0`
- Require `sdk: ^3.6.0`

## 1.3.5

- Add `camel` to `extension CaseHelper on String`.
- Support the latest `package:analyzer` and `package:source_gen`.
- Require `sdk: ^3.4.0`

## 1.3.4

- Require `analyzer: >=5.12.0 <7.0.0`
- Require `sdk: '>=2.19.0 <3.0.0'`

## 1.3.3

- Require `analyzer: '>=4.6.0 <6.0.0'`
- Require `sdk: '>=2.17.0 <3.0.0'`

## 1.3.2

- Support the latest version of `package:analyzer`.

## 1.3.1

- Support the latest version of `package:analyzer`.

## 1.3.0

- Added `extension CaseHelper on String` to preform common, identifier-related
  conversions.
- Added an example

## 1.2.1

- More efficiently escape strings with both single and double quotes.

## 1.2.0

- Support the latest version of `package:analyzer`.

## 1.1.0

- Added `typeArgumentsOf` extension to `DartType`.

## 1.0.0

- First release!
