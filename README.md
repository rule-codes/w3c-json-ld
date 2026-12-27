# w3c-json-ld

Use this package when you write or read JSON-LD 1.1 documents in their compacted form, such as the structured data a web page carries in <script type="application/ld+json">.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/w3c-json-ld", branch: "main")`
- `.product(name: "W3C JSON LD", package: "w3c-json-ld")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `W3C JSON LD` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### W3C_JSON_LD

- `W3C.JSONLD` (enum)
- `W3C.JSONLD.Context` (enum)
- `W3C.JSONLD.Context.Active` (struct)
- `W3C.JSONLD.Context.Definition` (struct)
- `W3C.JSONLD.Context.Loader` (struct)
- `W3C.JSONLD.Context.Position` (enum)
- `W3C.JSONLD.Context.Term` (struct)
- `W3C.JSONLD.Document` (struct)
- `W3C.JSONLD.Document.Body` (enum)
- `W3C.JSONLD.Error` (enum)
- `W3C.JSONLD.Literal` (struct)
- `W3C.JSONLD.Literal.Direction` (enum)
- `W3C.JSONLD.Literal.Scalar` (enum)
- `W3C.JSONLD.Node` (struct)
- `W3C.JSONLD.Node.Property` (struct)
- `W3C.JSONLD.Representable` (protocol)
- `W3C.JSONLD.Value` (enum)
