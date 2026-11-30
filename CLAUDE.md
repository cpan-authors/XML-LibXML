# CLAUDE.md

## Project Overview

XML::LibXML is a Perl XS binding to the Gnome libxml2 C library, providing a full DOM, XPath, SAX, RelaxNG/Schema validation, and streaming Reader interface for XML processing. It is a mature CPAN distribution.

## ⚠️ THIS IS A BINDING — DO NOT REIMPLEMENT LIBXML2 ⚠️

**XML::LibXML is an interface to libxml2. Its job is to expose libxml2 to Perl, not to reproduce, predict, or patch over libxml2's internal logic.** This rule applies to every fix, feature, and review in this repo, and it takes priority over "the quickest way to make the test pass."

Before writing C/XS that touches libxml2 data structures, ask: **does libxml2 already have a function that does this?** If it does, call it and act on its documented return value. Hand-written copies of upstream logic drift from upstream across the 2.9–2.15 range we support, and that drift has repeatedly produced use-after-free, double-free, and leak bugs in this binding.

**Do:**
- Call the public libxml2 API (`xmlDOMWrapAdoptNode`, `xmlDOMWrapReconcileNamespaces`, `xmlAddChild`, `xmlSetNsProp`, `xmlSearchNsByHref`, …) and react to what it returns, e.g. whether `xmlAddChild` returned a different node because it merged text.
- Combine upstream primitives when no single one fits. Keep the binding's own code to the minimum glue, e.g. restoring a field that a documented upstream call drops.
- Match how sibling code paths already do it. If the move path uses an upstream primitive, the copy path should too.
- When libxml2 genuinely can't do something, say so in a comment that names the libxml2 function and its limitation, and keep the workaround small.

**Do not:**
- Edit libxml2's internal linked lists or ownership chains by hand (`doc->oldNs`, `node->nsDef`, `properties`, `children`/`last`, dictionary-owned strings), or work out by hand which namespace, string, or node libxml2 should own.
- Predict libxml2's behaviour instead of observing it, for example deciding in advance whether `xmlAddSibling` will merge adjacent text nodes (the root cause of the double-free in GH #246), or redoing `xmlInsertProp`'s attribute lookup.
- Rely on an upstream function's *side effects* (e.g. calling `xmlSearchNsByHref` only so that it sets up `doc->oldNs`) or on internal/static libxml2 functions.
- Copy algorithms out of libxml2's `tree.c`/`parser.c` into `dom.c` or `LibXML.xs`.
- Build new XML-processing functionality in C/XS that libxml2 doesn't provide. Perl-side conveniences over existing libxml2 capabilities (iterators, tied hashes, etc.) are fine; new API surface should map onto what libxml2 can do.

**When reviewing**, flag any reimplementation of upstream logic as a finding, even if the tests pass. To verify libxml2 behaviour, read its source or write a small C program against each locally available libxml2 version. Don't guess.

## Build and Test

```bash
perl Makefile.PL          # Configure (detects libxml2 via Alien::Libxml2)
make                      # Compile XS/C code
make test                 # Run test suite (~80 test files)
make install              # Install module + register SAX parsers
make pod_docs             # Regenerate POD from docs/libxml.dbk (uses XML::LibXML; run after editing .dbk)
```

POD files (`LibXML.pod`, `lib/XML/LibXML/**/*.pod`) are generated from `docs/libxml.dbk` but **tracked in git** — bison-style. After editing the `.dbk`, run `make pod_docs` and commit the regenerated `.pod` files alongside it. CI fails on drift via the `pod-drift` job.

**Build options:**
- `XMLPREFIX=/path` — use a custom libxml2 installation
- `SKIP_SAX_INSTALL=1` — skip SAX parser registration during install

**System dependencies:** libxml2 development headers (e.g. `libxml2-dev` on Debian/Ubuntu).

## Architecture

```
LibXML.pm + lib/XML/LibXML/*.pm   (Perl API)
        ↓
LibXML.xs / Devel.xs              (XS binding layer)
        ↓
dom.c, perl-libxml-mm.c,          (C wrappers: DOM ops, memory mgmt,
 perl-libxml-sax.c, xpath.c)       SAX handlers, XPath helpers)
        ↓
libxml2                           (system C library)
```

### Key source files

| File | Role |
|------|------|
| `LibXML.pm` | Main module — parser creation, config, proxy node registry, constants |
| `LibXML.xs` | XS bindings — DOM, parsing, XPath, SAX, Reader, error handling |
| `dom.c` / `dom.h` | DOM wrapper functions (node ops, namespace reconciliation) |
| `perl-libxml-mm.c` / `.h` | ProxyNode memory management, UTF-8 conversion, ref counting |
| `perl-libxml-sax.c` / `.h` | SAX event handler dispatch to Perl callbacks |
| `xpath.c` / `xpath.h` | XPath context management, function/variable registration |
| `typemap` | XS type mappings between C and Perl types |

### Key Perl modules (`lib/XML/LibXML/`)

- `Reader.pm` — streaming XML reader (requires libxml2 >= 2.6.21)
- `SAX.pm`, `SAX/*.pm` — SAX parser interface (requires XML::SAX)
- `XPathContext.pm` — advanced XPath with registered functions/variables
- `Error.pm` — structured error/exception handling
- `NodeList.pm` — node collection with iterator support
- `Common.pm` — shared encoding utilities and constants

## Testing

- Framework: `Test::More` with `Test::Count` annotations (`# TEST` markers)
- Test data lives in `t/` (test scripts) and `test/` (XML fixtures, schemas, DTDs)
- Helper modules in `t/lib/` (TestHelpers.pm, Counter.pm, etc.)
- Tests must **not** access external network resources
- Developer/release tests (pod, kwalitee, trailing-space) run when `AUTHOR_TESTING=1`

## Compatibility

- **Perl:** 5.8.1+ required
- **libxml2:** 2.6.16+ required; features conditionally compiled based on version:
  - `HAVE_SCHEMAS` (>= 2.5.10) — RelaxNG and XML Schema
  - `HAVE_READER_SUPPORT` / `WITH_SERRORS` (>= 2.6.21) — Reader API, structured errors
- **Threads:** optional support via `:threads_shared` import tag

### libxml2 versions in the wild

The same XML::LibXML build can behave very differently depending on the linked libxml2. Distros span a wide range:

- **2.9.x** — RHEL 7–9, Ubuntu LTS up to 24.04, Debian 11–13, Alpine ≤ 3.16. Still the most common in production. RHEL 7 ELS pins 2.9.1 (2013); most others pin 2.9.10 / 2.9.13 / 2.9.14 with backported CVE fixes.
- **2.10–2.13** — Fedora, Alpine 3.17–3.21, openSUSE Leap, RHEL 10, Debian sid.
- **2.14–2.15** — Arch, FreeBSD/OpenBSD/NetBSD, Homebrew/MacPorts, openSUSE Tumbleweed, Ubuntu 26.04 dev.

Notable upstream milestones (helpful when triaging bug reports):
- **2.11.0** (2023-04) — major entity-expansion-attack hardening
- **2.12.0** (2023-11) — quadratic-parsing fixes across the XML parser
- **2.13.0** (2024-06) — reliable malloc-failure reporting in core code
- **2.14.0** (2025-03) — full HTML5 tokenizer conformance

Ask bug reporters for the linked libxml2 version: `perl -MXML::LibXML -E 'say XML::LibXML::LIBXML_DOTTED_VERSION'`. A failing test on RHEL 8 (2.9.7) is often a fixed-upstream bug, not an XML::LibXML bug.

Quirk: Debian trixie's package version reads `2.12.7+really2.9.14` — the binary is actually **2.9.14**, not 2.12.x (Debian's "+really" downgrade convention). Repology and naive version checks will mislead.

See the wiki for full tables:
- [libxml2 release history](https://github.com/cpan-authors/XML-LibXML/wiki/libxml2-hist) — every upstream release 2016–present
- [libxml2 distro versions](https://github.com/cpan-authors/XML-LibXML/wiki/libxml2-distro-versions) — per-distro shipped versions and lag

## Coding Conventions

### C code (from HACKING.txt)
- 4-space indent, no tabs
- Opening braces on separate line
- snake_case identifiers; type names end in `_t`, struct names in `_struct`
- No declarations after statements
- Always use braces for if/while blocks

### Perl code
- Avoid `unless`, `until` — use `if !` / `if not`
- Avoid trailing statement modifiers

### XS code (`LibXML.xs`, `Devel.xs`)
- Comments **between XSUB definitions** (XS top level) must use `#` line comments, not C-style `/* */`. `xsubpp` parses lines starting with ` *` as function-definition attempts and fails with `Cannot parse function definition`. C-style comments are only safe inside `CODE:` / `PREINIT:` blocks and in the C preamble before the first `MODULE =` line.
- Always run `make` locally after editing `.xs` files — `xsubpp` errors are not caught by Perl syntax checks.

### General
- External DTD/entity loading is disabled by default (security)

## Entity loaders, `no_network`, and `XML_PARSE_NONET`

This area has caused a wrong-headed "security fix" to ship once (PR #143, reverted per [GH #168](https://github.com/cpan-authors/XML-LibXML/issues/168) at the libxml2 author's request). Read this section before changing anything in `LibXML_load_external_entity`, `LibXML_init_parser`, `_externalEntityLoader`, or the Schema/RelaxNG NONET swap blocks.

**The contract:**

- `XML_PARSE_NONET` (and `no_network => 1` on a parser) polices libxml2's **default** loader only. It selects `xmlNoNetExternalEntityLoader` in place of the default. It is not a process-wide "no network ever" switch.
- Calling `XML::LibXML::externalEntityLoader(\&cb)` — or, in C, `xmlSetExternalEntityLoader(...)` — is an **explicit opt-out** of libxml2's network policy. The caller becomes the sole authority for entity resolution. We do not second-guess them.
- For per-parser isolation that does **not** mutate process-global state, the upstream-blessed primitive is `xmlCtxtSetResourceLoader` (libxml2 ≥ 2.14). Anything else — mutexes around `xmlSetExternalEntityLoader`, URL filters, callback-wrapping — is a workaround that fights the upstream design.

**Therefore, do not:**

- Add URL-scheme filters inside `LibXML_load_external_entity`. That function dispatches to user Perl code; the user's code is the policy authority, not us.
- Remove the `EXTERNAL_ENTITY_LOADER_FUNC == NULL` guards in the five Schema/RelaxNG NONET swap sites (RelaxNG `parse_location`, RelaxNG `parse_buffer`, RelaxNG `parse_fh`, Schema `parse_location`, Schema `parse_buffer` in `LibXML.xs`). Those guards exist *because* a user-installed global loader must take precedence.
- Wrap the user's callback to "enforce" `no_network` against it. Same reason.
- Conflate the lifecycle bugs in `_externalEntityLoader` (real: SV leak, use-after-free, write-once — fixed in PR #138) with the supposed `no_network` bypass (not a bug: the user opted out). They are unrelated.

**Worked example:** [GH #168](https://github.com/cpan-authors/XML-LibXML/issues/168) (revert request), [GH #133](https://github.com/cpan-authors/XML-LibXML/issues/133) (the bogus premise), [GH #143](https://github.com/cpan-authors/XML-LibXML/pull/143) (the reverted PR).

## Contributing Guidelines

- All changes **must pass CI** before being submitted
- Keep changes **focused on the requested fix** — do not add unrelated cleanup, refactoring, or scope expansion
- Do **not** edit or re-sort `MANIFEST` — it is generated by `make manifest`
- `README.md` is a hand-maintained markdown file (not currently auto-generated; `LibXML.pm` has no POD). Edit it directly when README content needs updating.
- Do **not** bump the version number or modify `Changes` — releases are performed by a human maintainer; bug fixes and feature PRs must never touch versioning or the changelog
- This is a volunteer-maintained open-source CPAN project. There are no customers. In PR descriptions, commit messages, issue comments and docs, refer to the people involved as **users**, **contributors**, **reporters** or **maintainers** — never "customer", "client", "account", "support ticket" or similar commercial framing. When a report came from someone specific, cite it (`GH #NNN`, `RT #NNN`) rather than describing who sent it.

## Verifying audit-flagged security findings

Static analysis flags **patterns** (global state, missing checks, removed guards). Patterns are not threat models. Before implementing an audit-flagged "fix" in this binding:

- State the threat model in one sentence. If you can't, the PR is not ready.
- Confirm the upstream contract that the fix relies on. When in doubt about libxml2 semantics, ask upstream — `nwellnhof` is reachable on this repo's issues and on [gitlab.gnome.org/GNOME/libxml2](https://gitlab.gnome.org/GNOME/libxml2).
- A URL-scheme allowlist matching three or four schemes (e.g. `http`/`https`/`ftp`) is **never** a security boundary. Do not add or accept such filters as a fix.
- If a proposed fix's own description names the "real" long-term answer (e.g. *"the right fix is `xmlCtxtSetResourceLoader`, but this is a short-term workaround"*), that is a signal to **stop and escalate**, not to ship the short-term version.
- Lifecycle/memory-safety bugs (leaks, use-after-free, write-once setters) are usually real and worth fixing. "User-installed callback receives URLs we'd otherwise block" is usually **not** a bug — the user opted out of our policy when they installed the callback. Do not conflate the two.

Worked example: PR #143 shipped against all five of these rules and had to be reverted at the libxml2 author's request. See the [Entity loaders](#entity-loaders-no_network-and-xml_parse_nonet) section above.

## Release Process (maintainer-only)

When cutting a release, the version string must be bumped in lockstep across **every** file below. CI does not enforce this — missed files ship to CPAN with the wrong `$VERSION`.

Version-bearing files (current as of 2.0210_11):

- `LibXML.pm` — `$VERSION = "X.YYYY"; # VERSION TEMPLATE: DO NOT CHANGE` (inside the `BEGIN` block)
- `lib/XML/LibXML/AttributeHash.pm`
- `lib/XML/LibXML/Boolean.pm`
- `lib/XML/LibXML/Common.pm`
- `lib/XML/LibXML/Devel.pm`
- `lib/XML/LibXML/ErrNo.pm`
- `lib/XML/LibXML/Error.pm`
- `lib/XML/LibXML/Literal.pm`
- `lib/XML/LibXML/NodeList.pm`
- `lib/XML/LibXML/Number.pm`
- `lib/XML/LibXML/Reader.pm`
- `lib/XML/LibXML/SAX.pm`
- `lib/XML/LibXML/SAX/Builder.pm`
- `lib/XML/LibXML/SAX/Generator.pm`
- `lib/XML/LibXML/SAX/Parser.pm`
- `lib/XML/LibXML/XPathContext.pm`
- `docs/libxml.dbk` — `<edition>X.YYYY</edition>` (used by `make docs`)

Every module line uses the exact marker `# VERSION TEMPLATE: DO NOT CHANGE`, so the canonical lookup is:

```bash
grep -rn "VERSION TEMPLATE: DO NOT CHANGE" LibXML.pm lib/
grep -n "<edition>" docs/libxml.dbk
```

Do **not** rely on `MYMETA.json`, `MYMETA.yml`, or `Makefile` — those are regenerated by `perl Makefile.PL` from `LibXML.pm`'s `$VERSION`.

Versioning rules:

- The trailing digit of the version must not be `0` (e.g. 2.0210 → 2.0211, not 2.0220). Trailing-zero versions are reserved.
- Developer / trial releases use a CPAN underscore version, e.g. `2.0210_11`. PAUSE recognizes the underscore and treats the upload as a developer release that is not indexed as the latest stable. Use this format when uploading test releases before cutting the real version. The same underscore string must be written into every version-bearing file listed above (the underscore is preserved verbatim in `$VERSION` strings and in the `<edition>` tag).
- Update `README.md`'s "Package History" section to record the new release line.
- Append a new entry to `Changes` dated in ISO format (`YYYY-MM-DD`), categorized as bug fixes / improvements / maintenance, with `GH #NNN` / `PR #NNN` / `RT #NNN` references so MetaCPAN auto-links them.

## CI

GitHub Actions (`.github/workflows/ci.yml`):
- **author-testing** — full release tests on Ubuntu (`make docs`, `make disttest`)
- **linux** — matrix across Perl 5.8 through devel via perldocker containers
- **macOS** — system Perl compatibility check

## Dependencies

**Runtime:** Alien::Libxml2 (>= 0.14), XML::SAX (>= 0.11), XML::SAX::Base, XML::NamespaceSupport (>= 1.07)
**Build:** Alien::Base::Wrapper, ExtUtils::MakeMaker
