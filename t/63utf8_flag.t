use strict;
use warnings;

# GH #72: parse_string behavior must not depend on Perl's internal
# string representation (the UTF-8 flag / is_utf8 state).

use Test::More tests => 20;
use XML::LibXML;

my $parser = XML::LibXML->new();

# --- UTF-8 declared, UTF-8 flag ON ---
{
    my $xml = qq{<?xml version="1.0" encoding="utf-8"?>\n<place>caf\x{e9}</place>};
    utf8::upgrade($xml);
    ok(utf8::is_utf8($xml), "utf8 decl + flag ON: flag is set");
    my $doc = eval { $parser->parse_string($xml) };
    ok($doc, "utf8 decl + flag ON: parses successfully")
        or diag("parse error: $@");
    if ($doc) {
        is($doc->documentElement->textContent, "caf\x{e9}",
           "utf8 decl + flag ON: content round-trips");
    }
}

# --- Latin-1 declared, UTF-8 flag OFF (raw bytes matching declaration) ---
{
    my $xml = "<?xml version='1.0' encoding='iso-8859-1'?>\n<place>caf\xe9</place>";
    ok( !utf8::is_utf8($xml), "latin1 decl + flag OFF: flag is off");
    my $doc = eval { $parser->parse_string($xml) };
    ok($doc, "latin1 decl + flag OFF: parses successfully")
        or diag("parse error: $@");
    if ($doc) {
        is($doc->documentElement->textContent, "caf\x{e9}",
           "latin1 decl + flag OFF: content round-trips");
    }
}

# --- Latin-1 declared, UTF-8 flag ON (after utf8::upgrade) ---
# Before the fix, the UTF-8 bytes were sent to libxml2 but the
# declaration said iso-8859-1, causing double-encoding.
{
    my $xml = "<?xml version='1.0' encoding='iso-8859-1'?>\n<place>caf\xe9</place>";
    utf8::upgrade($xml);
    ok(utf8::is_utf8($xml), "latin1 decl + flag ON: flag is set after upgrade");
    my $doc = eval { $parser->parse_string($xml) };
    ok($doc, "latin1 decl + flag ON: parses successfully")
        or diag("parse error: $@");
    if ($doc) {
        is($doc->documentElement->textContent, "caf\x{e9}",
           "latin1 decl + flag ON: content round-trips");
    }
}

# --- UTF-8 declared, UTF-8 flag OFF (after utf8::downgrade) ---
# Byte 0xe9 is not valid UTF-8; libxml2 correctly rejects it.
{
    my $xml = qq{<?xml version="1.0" encoding="utf-8"?>\n<place>caf\xe9</place>};
    ok( !utf8::is_utf8($xml), "utf8 decl + flag OFF: flag is off");
    my $doc = eval { $parser->parse_string($xml) };
    ok( !$doc, "utf8 decl + flag OFF: correctly rejects invalid bytes");
    like($@, qr/(?:parser error|I\/O error|Invalid bytes)/i,
         "utf8 decl + flag OFF: reports a parse error");
}

# --- load_xml interface (delegates to parse_string) ---
{
    my $xml = "<?xml version='1.0' encoding='iso-8859-1'?>\n<place>caf\xe9</place>";
    utf8::upgrade($xml);
    my $doc = eval { XML::LibXML->load_xml(string => $xml) };
    ok($doc, "load_xml: latin1 decl + flag ON parses")
        or diag("parse error: $@");
    if ($doc) {
        is($doc->documentElement->textContent, "caf\x{e9}",
           "load_xml: content round-trips");
    }
}

# --- No encoding declaration, UTF-8 flag ON ---
{
    my $xml = "<root>caf\xe9</root>";
    utf8::upgrade($xml);
    my $doc = eval { $parser->parse_string($xml) };
    ok($doc, "no decl + flag ON: parses successfully")
        or diag("parse error: $@");
    if ($doc) {
        is($doc->documentElement->textContent, "caf\x{e9}",
           "no decl + flag ON: content round-trips");
    }
}

# --- Standalone attribute preserved after encoding strip ---
{
    my $xml = qq{<?xml version="1.0" encoding="iso-8859-1" standalone="yes"?>\n<r>caf\xe9</r>};
    utf8::upgrade($xml);
    my $doc = eval { $parser->parse_string($xml) };
    ok($doc, "standalone preserved: parses") or diag("parse error: $@");
    is($doc->standalone, 1, "standalone preserved: standalone=1") if $doc;
}

# --- parse_string must not modify the caller's string ---
{
    my $xml = qq{<?xml version="1.0" encoding="utf-8"?>\n<place>caf\x{e9}</place>};
    utf8::upgrade($xml);
    my $orig = $xml;
    eval { $parser->parse_string($xml) };
    # TEST
    is($xml, $orig, "caller string not modified after parse_string");
    # TEST
    ok(utf8::is_utf8($xml), "caller string UTF-8 flag preserved");
}
