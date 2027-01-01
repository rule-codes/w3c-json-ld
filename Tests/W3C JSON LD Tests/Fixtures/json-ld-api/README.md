# Test cases of w3c/json-ld-api

From the `tests/` folder of https://github.com/w3c/json-ld-api at commit `fd4f7eb41f679fb73a54923143c473c3a1d06093`. `LICENSE.md` is the test suite's licence file and `LICENSE-repository.md` the repository's. The suite is dual-licensed by W3C; this copy is used under the W3C 3-clause BSD License.

Run: every case of `expand-manifest.jsonld` (389) and `compact-manifest.jsonld` (247). What the package leaves out, and why, is stated in rule.codes' inventory and shown in the README of the package.

Not run, their manifests kept as the list of cases:

| Manifest | Cases | Why |
|---|---|---|
| `remote-doc-manifest.jsonld` | 18 | Loading a document over HTTP (links, redirects, content types); the package loads no documents. |
| `flatten-manifest.jsonld` | 58 | The package has no flattening. |
| `toRdf-manifest.jsonld` | 468 | The package does not convert to RDF. |
| `fromRdf-manifest.jsonld` | 54 | The package does not convert from RDF. |
| `html-manifest.jsonld` | 50 | The package reads no HTML. |
