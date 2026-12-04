use strict;
use warnings;
use utf8;

use Test::More tests => 42;

use XML::LibXML;

# ========= isValidName =========

# --- valid XML Names ---

# TEST
ok( XML::LibXML::isValidName("foo"), "Name: simple name" );

# TEST
ok( XML::LibXML::isValidName("foo:bar"), "Name: qualified name with colon" );

# TEST
ok( XML::LibXML::isValidName("_private"), "Name: starts with underscore" );

# TEST
ok( XML::LibXML::isValidName(":legacy"), "Name: starts with colon" );

# TEST
ok( XML::LibXML::isValidName("foo-bar"), "Name: hyphen in name" );

# TEST
ok( XML::LibXML::isValidName("foo.bar"), "Name: dot in name" );

# TEST
ok( XML::LibXML::isValidName("x"), "Name: single character" );

# TEST
ok( XML::LibXML::isValidName("élément"), "Name: Unicode letters (UTF-8)" );

# --- invalid XML Names ---

# TEST
ok( !XML::LibXML::isValidName("1foo"), "Name: starts with digit" );

# TEST
ok( !XML::LibXML::isValidName("-foo"), "Name: starts with hyphen" );

# TEST
ok( !XML::LibXML::isValidName(".foo"), "Name: starts with dot" );

# TEST
ok( !XML::LibXML::isValidName("foo bar"), "Name: contains space" );

# TEST
ok( !XML::LibXML::isValidName(""), "Name: empty string" );

# TEST
ok( !XML::LibXML::isValidName(undef), "Name: undef" );

# TEST
ok( !XML::LibXML::isValidName("foo<bar"), "Name: contains less-than" );

# --- class method syntax ---

# TEST
ok( XML::LibXML->isValidName("foo"),
    "Name: callable as class method" );

# --- consistency with createElement ---

# TEST
{
    my $doc = XML::LibXML::Document->new();
    my $el = eval { $doc->createElement("valid-name"); 1 };
    ok( $el && XML::LibXML::isValidName("valid-name"),
        "Name: agrees with createElement on valid name" );
}

# TEST
{
    my $doc = XML::LibXML::Document->new();
    my $el = eval { $doc->createElement("1invalid"); 1 };
    ok( !$el && !XML::LibXML::isValidName("1invalid"),
        "Name: agrees with createElement on invalid name" );
}

# ========= isValidNCName =========

# TEST
ok( XML::LibXML::isValidNCName("foo"), "NCName: simple name" );

# TEST
ok( XML::LibXML::isValidNCName("_private"), "NCName: starts with underscore" );

# TEST
ok( XML::LibXML::isValidNCName("foo-bar"), "NCName: hyphen in name" );

# TEST
ok( XML::LibXML::isValidNCName("foo.bar"), "NCName: dot in name" );

# TEST
ok( XML::LibXML::isValidNCName("élément"), "NCName: Unicode letters" );

# TEST
ok( !XML::LibXML::isValidNCName("foo:bar"), "NCName: colon rejected" );

# TEST
ok( !XML::LibXML::isValidNCName(":legacy"), "NCName: leading colon rejected" );

# TEST
ok( !XML::LibXML::isValidNCName("1foo"), "NCName: starts with digit" );

# TEST
ok( !XML::LibXML::isValidNCName(""), "NCName: empty string" );

# TEST
ok( !XML::LibXML::isValidNCName(undef), "NCName: undef" );

# TEST
ok( XML::LibXML->isValidNCName("foo"),
    "NCName: callable as class method" );

# ========= isValidQName =========

# TEST
ok( XML::LibXML::isValidQName("foo"), "QName: unprefixed" );

# TEST
ok( XML::LibXML::isValidQName("ns:local"), "QName: prefix:local" );

# TEST
ok( XML::LibXML::isValidQName("_p:_l"), "QName: underscored prefix and local" );

# TEST
ok( XML::LibXML::isValidQName("espace:nommé"), "QName: Unicode in local part" );

# TEST
ok( !XML::LibXML::isValidQName(":foo"), "QName: leading colon rejected" );

# TEST
ok( !XML::LibXML::isValidQName("a:b:c"), "QName: multiple colons rejected" );

# TEST
ok( !XML::LibXML::isValidQName("1ns:foo"), "QName: prefix starts with digit" );

# TEST
ok( !XML::LibXML::isValidQName("ns:1foo"), "QName: local starts with digit" );

# TEST
ok( !XML::LibXML::isValidQName(""), "QName: empty string" );

# TEST
ok( !XML::LibXML::isValidQName(undef), "QName: undef" );

# TEST
ok( XML::LibXML->isValidQName("foo"),
    "QName: callable as class method" );

# --- cross-validation ---

# TEST
{
    ok( XML::LibXML::isValidQName("ns:local")
        && XML::LibXML::isValidNCName("ns")
        && XML::LibXML::isValidNCName("local"),
        "QName parts are valid NCNames" );
}

# TEST
{
    ok( XML::LibXML::isValidName("foo:bar:baz")
        && !XML::LibXML::isValidQName("foo:bar:baz"),
        "Name allows multiple colons, QName does not" );
}
