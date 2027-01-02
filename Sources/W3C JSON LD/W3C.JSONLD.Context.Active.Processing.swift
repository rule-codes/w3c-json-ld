import W3C

extension W3C.JSONLD.Context.Active {

    static let limit = 32

    private var hasProtectedTerm: Bool {
        terms.values.contains { $0.protected == true }
    }

    func applying(
        _ context: W3C.JSONLD.Context,
        _ processing: Processing
    ) throws(W3C.JSONLD.Error) -> Self {
        var result = self
        var processing = processing
        if case .definition(let definition) = context, let propagates = definition.propagates {
            processing.propagates = propagates
        }
        if !processing.propagates, result.previous.isEmpty {
            result.previous = [self]
        }
        let contexts: [W3C.JSONLD.Context] =
            if case .list(let contexts) = context { contexts } else { [context] }
        for context in contexts {
            switch context {
            case .null:
                if !processing.overridesProtected, result.hasProtectedTerm {
                    throw .keyword("@context")
                }
                let earlier = result
                result = Self(base: location)
                result.references = earlier.references
                if !processing.propagates {
                    result.previous = [earlier]
                }

            case .iri(let reference):
                let iri = W3C.JSONLD.resolve(reference, against: processing.location)
                if processing.visited.contains(iri) {
                    guard !processing.validatesScoped else { throw .recursion(iri) }
                    continue
                }
                guard processing.visited.count < Self.limit else { throw .recursion(iri) }
                guard let loaded = processing.loader.load(iri) else { throw .context(iri) }
                var remote = processing
                remote.visited.append(iri)
                remote.location = iri
                result = try result.applying(loaded, remote)

            case .list:
                result = try result.applying(context, processing)

            case .definition(let definition):
                try result.merge(definition, processing)
            }
        }
        return result
    }

    private mutating func merge(
        _ source: W3C.JSONLD.Context.Definition,
        _ processing: Processing
    ) throws(W3C.JSONLD.Error) {
        var definition = source
        if let reference = source.imported {
            let iri = W3C.JSONLD.resolve(reference, against: processing.location)
            guard let loaded = processing.loader.load(iri) else { throw .context(iri) }
            guard case .definition(var merged) = loaded, merged.imported == nil else { throw .keyword("@import") }
            let overridden = Set(source.terms.map({ $0.name }))
            merged.terms = merged.terms.filter { !overridden.contains($0.name) } + source.terms
            merged.base = source.base ?? (source.nulls.contains("@base") ? nil : merged.base)
            merged.vocabulary = source.vocabulary ?? (source.nulls.contains("@vocab") ? nil : merged.vocabulary)
            merged.language = source.language ?? (source.nulls.contains("@language") ? nil : merged.language)
            merged.direction = source.direction ?? (source.nulls.contains("@direction") ? nil : merged.direction)
            merged.nulls.formUnion(source.nulls)
            merged.protected = source.protected ?? merged.protected
            definition = merged
        }
        if processing.visited.isEmpty {
            if definition.nulls.contains("@base") {
                base = nil
            } else if let reference = definition.base {
                if W3C.JSONLD.isAbsolute(reference) {
                    base = reference
                } else if base != nil {
                    base = resolve(reference)
                } else {
                    throw .keyword("@base")
                }
            }
        }
        if definition.nulls.contains("@vocab") {
            vocabulary = nil
        } else if let reference = definition.vocabulary, !W3C.JSONLD.looksLikeKeyword(reference) {
            var iri = expand(reference, at: .vocabulary)
            if reference.isEmpty || (!reference.contains(":") && vocabulary == nil) {
                iri = iri.map(resolve)
            }
            guard let iri, W3C.JSONLD.isAbsolute(iri) || W3C.JSONLD.isBlank(iri) else { throw .keyword("@vocab") }
            vocabulary = iri
        }
        if definition.nulls.contains("@language") {
            language = nil
        } else if let tag = definition.language {
            language = tag
        }
        if definition.nulls.contains("@direction") {
            direction = nil
        } else if let written = definition.direction {
            direction = written
        }
        var builder = Builder(processing: processing, protected: definition.protected ?? false)
        for term in definition.terms {
            builder.local[term.name] = term
        }
        for term in definition.terms {
            try define(term.name, &builder)
        }
    }

    private mutating func expand(
        _ value: String,
        defining builder: inout Builder
    ) throws(W3C.JSONLD.Error) -> String? {
        if W3C.JSONLD.isKeyword(value) { return value }
        if W3C.JSONLD.looksLikeKeyword(value) { return nil }
        if builder.local[value] != nil, builder.defined[value] != true {
            try define(value, &builder)
        }
        if let colon = value.dropFirst().firstIndex(of: ":") {
            let prefix = String(value[..<colon])
            if prefix != "_", !value[value.index(after: colon)...].hasPrefix("//"), builder.local[prefix] != nil,
                builder.defined[prefix] != true
            {
                try define(prefix, &builder)
            }
        }
        return expand(value, at: .vocabulary)
    }

    private mutating func define(_ name: String, _ builder: inout Builder) throws(W3C.JSONLD.Error) {
        if let done = builder.defined[name] {
            guard done else { throw .recursion(name) }
            return
        }
        guard let source = builder.local[name] else { return }
        builder.defined[name] = false
        if name != "@type", W3C.JSONLD.looksLikeKeyword(name) {
            builder.defined[name] = true
            return
        }
        let earlier = terms.removeValue(forKey: name)
        guard var term = try resolved(source, &builder) else {
            terms[name] = earlier
            builder.defined[name] = true
            return
        }
        if let earlier, earlier.protected == true, !builder.processing.overridesProtected {
            var compared = term
            compared.protected = earlier.protected
            compared.isExpanded = earlier.isExpanded
            compared.location = earlier.location
            guard compared == earlier else { throw .keyword("@protected") }
            term = earlier
        }
        terms[name] = term
        builder.defined[name] = true
    }

    private mutating func resolved(
        _ source: W3C.JSONLD.Context.Term,
        _ builder: inout Builder
    ) throws(W3C.JSONLD.Error) -> W3C.JSONLD.Context.Term? {
        let name = source.name
        var term = source
        term.protected = source.protected ?? (builder.protected ? true : nil)
        term.location = builder.processing.location
        if name == "@type" {
            term.id = "@type"
            term.prefix = false
            return term
        }
        if let type = source.type {
            guard let iri = try expand(type, defining: &builder),
                ["@id", "@vocab", "@json", "@none"].contains(iri) || W3C.JSONLD.isAbsolute(iri)
            else { throw .keyword("@type") }
            term.type = iri
        }
        if let reverse = source.reverse {
            guard source.id == nil, source.nest == nil else { throw .keyword("@reverse") }
            if W3C.JSONLD.looksLikeKeyword(reverse), !W3C.JSONLD.isKeyword(reverse) { return nil }
            guard let iri = try expand(reverse, defining: &builder), W3C.JSONLD.isAbsolute(iri) || W3C.JSONLD.isBlank(iri)
            else { throw .keyword("@id") }
            guard source.containers.isEmpty || source.containers == ["@set"] || source.containers == ["@index"] else {
                throw .keyword("@reverse")
            }
            term.id = iri
            term.reverse = iri
            term.prefix = false
            return term
        }
        var prefix = false
        if source.isNull {
            term.id = nil
        } else if let id = source.id, id != name {
            if !W3C.JSONLD.isKeyword(id), W3C.JSONLD.looksLikeKeyword(id) { return nil }
            guard let iri = try expand(id, defining: &builder),
                W3C.JSONLD.isKeyword(iri) || W3C.JSONLD.isAbsolute(iri) || W3C.JSONLD.isBlank(iri)
            else { throw .keyword("@id") }
            guard iri != "@context", iri != "@preserve" else { throw .keyword("@id") }
            term.id = iri
            if name.dropFirst().dropLast().contains(":") || name.contains("/") {
                builder.defined[name] = true
                guard try expand(name, defining: &builder) == iri else { throw .keyword("@id") }
            } else if source.isSimple, !name.contains(":") {
                prefix = W3C.JSONLD.isBlank(iri) || iri.last.map(W3C.JSONLD.Context.Term.delimiters.contains) == true
            }
        } else if let colon = name.dropFirst().firstIndex(of: ":") {
            let head = String(name[..<colon])
            if builder.local[head] != nil, !name[name.index(after: colon)...].hasPrefix("//") {
                try define(head, &builder)
            }
            if let iri = terms[head]?.id {
                term.id = iri + name[name.index(after: colon)...]
            } else {
                term.id = name
            }
        } else if name.contains("/") {
            guard let iri = expand(name, at: .vocabulary), W3C.JSONLD.isAbsolute(iri) else { throw .keyword("@id") }
            term.id = iri
        } else if let vocabulary {
            term.id = vocabulary + name
        } else {
            throw .keyword("@id")
        }
        try check(container: &term, source)
        if let index = source.index {
            guard term.containers.contains("@index"), let iri = try expand(index, defining: &builder),
                W3C.JSONLD.isAbsolute(iri)
            else { throw .keyword("@index") }
        }
        if let context = source.context {
            var scoped = builder.processing
            scoped.overridesProtected = true
            scoped.validatesScoped = false
            scoped.propagates = true
            if !scoped.scopes.contains(name), scoped.scopes.count < Self.limit {
                scoped.scopes.append(name)
                _ = try applying(context, scoped)
            }
        }
        if term.type != nil {
            term.language = nil
            term.direction = nil
            term.nulls.subtract(["@language", "@direction"])
        }
        if let nest = source.nest {
            guard nest == "@nest" || !W3C.JSONLD.isKeyword(nest) else { throw .keyword("@nest") }
        }
        if let written = source.prefix {
            guard !name.contains(":"), !name.contains("/") else { throw .keyword(name) }
            if written, let id = term.id, W3C.JSONLD.isKeyword(id) { throw .keyword("@prefix") }
            prefix = written
        }
        term.prefix = prefix
        return term
    }

    private func check(
        container term: inout W3C.JSONLD.Context.Term,
        _ source: W3C.JSONLD.Context.Term
    ) throws(W3C.JSONLD.Error) {
        var containers = source.containers
        guard !source.nulls.contains("@container") else { throw .keyword("@container") }
        guard !containers.isEmpty else { return }
        guard containers.isSubset(of: ["@graph", "@id", "@index", "@language", "@list", "@set", "@type"]) else {
            throw .keyword("@container")
        }
        containers.remove("@set")
        if source.containers.contains("@set"), containers.contains("@list") { throw .keyword("@container") }
        if containers.contains("@graph") {
            containers.remove("@graph")
            guard containers.isEmpty || containers == ["@id"] || containers == ["@index"] else {
                throw .keyword("@container")
            }
        } else if containers.count > 1 {
            throw .keyword("@container")
        }
        if source.containers.contains("@type") {
            term.type = term.type ?? "@id"
            guard term.type == "@id" || term.type == "@vocab" else { throw .keyword("@type") }
        }
    }
}

extension W3C.JSONLD.Context.Active {

    struct Processing {

        var loader: W3C.JSONLD.Context.Loader

        var location: String?

        var visited: [String] = []

        var scopes: [String] = []

        var overridesProtected = false

        var propagates = true

        var validatesScoped = true
    }
}
