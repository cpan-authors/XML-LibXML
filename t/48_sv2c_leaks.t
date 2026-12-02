# Regression tests for Sv2C/nodeSv2C memory leaks.
# These exercise code paths where allocated strings were not freed.
# The actual leaks are only detectable under valgrind or ASan; these tests
# verify the code paths execute correctly and don't crash.

use strict;
use warnings;
use Test::More tests => 11;

use XML::LibXML;

# --- Attr::new: name and value must be freed after xmlNewProp copies them ---

{
    my $attr = XML::LibXML::Attr->new("href", "http://example.com");
    ok(defined $attr, "Attr->new returns a defined attribute"); # TEST
    is($attr->nodeName, "href", "Attr->new name is correct"); # TEST
    is($attr->value, "http://example.com", "Attr->new value is correct"); # TEST
}

{
    my $attr = XML::LibXML::Attr->new("data", "");
    ok(defined $attr, "Attr->new with empty value returns defined attribute"); # TEST
    is($attr->value, "", "Attr->new empty value is correct"); # TEST
}

# Attr->new with undef name must not leak value
{
    my $attr = XML::LibXML::Attr->new(undef, "leaked?");
    ok(!defined $attr, "Attr->new with undef name returns undef"); # TEST
}

# Multiple Attr::new calls to exercise the freed path under ASan
{
    for my $i (1..100) {
        my $attr = XML::LibXML::Attr->new("key$i", "value$i" x 10);
    }
    pass("100 Attr->new calls complete without crash"); # TEST
}

# --- setNamespaceDeclPrefix: normal operation (leak path is on croak) ---

{
    my $doc = XML::LibXML::Document->new("1.0", "UTF-8");
    my $root = $doc->createElementNS("http://example.com/ns", "ex:root");
    $doc->setDocumentElement($root);

    my $result = $root->setNamespaceDeclPrefix("ex", "ns");
    is($result, 1, "setNamespaceDeclPrefix renames prefix"); # TEST
    is($root->nodeName, "ns:root", "element name uses new prefix"); # TEST
}

# --- Attr::_setNamespace: nsURI freed on early exit (no parent) ---

{
    my $attr = XML::LibXML::Attr->new("test", "value");
    # Attr with no parent — Perl wrapper returns 0 (XS returns undef)
    my $result = $attr->setNamespace("http://example.com/ns", "ex");
    is($result, 0, "setNamespace on parentless attr returns 0"); # TEST
}

# Attr::_setNamespace with empty URI clears namespace
{
    my $doc = XML::LibXML::Document->new("1.0", "UTF-8");
    my $root = $doc->createElementNS("http://example.com/ns", "ex:root");
    $doc->setDocumentElement($root);
    $root->setAttributeNS("http://example.com/ns", "ex:attr", "val");
    my $attr = $root->getAttributeNodeNS("http://example.com/ns", "attr");

    my $result = $attr->setNamespace("", undef);
    is($result, 1, "setNamespace('','') on attr with parent returns 1"); # TEST
}
