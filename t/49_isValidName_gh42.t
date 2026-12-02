use strict;
use warnings;
use utf8;

# Should be 18.
use Test::More tests => 18;

use XML::LibXML;

# --- valid XML Names ---

# TEST
ok( XML::LibXML::isValidName("foo"), "simple name" );

# TEST
ok( XML::LibXML::isValidName("foo:bar"), "qualified name with colon" );

# TEST
ok( XML::LibXML::isValidName("_private"), "starts with underscore" );

# TEST
ok( XML::LibXML::isValidName(":legacy"), "starts with colon" );

# TEST
ok( XML::LibXML::isValidName("foo-bar"), "hyphen in name" );

# TEST
ok( XML::LibXML::isValidName("foo.bar"), "dot in name" );

# TEST
ok( XML::LibXML::isValidName("x"), "single character" );

# TEST
ok( XML::LibXML::isValidName("élément"), "Unicode letters (UTF-8)" );

# --- invalid XML Names ---

# TEST
ok( !XML::LibXML::isValidName("1foo"), "starts with digit" );

# TEST
ok( !XML::LibXML::isValidName("-foo"), "starts with hyphen" );

# TEST
ok( !XML::LibXML::isValidName(".foo"), "starts with dot" );

# TEST
ok( !XML::LibXML::isValidName("foo bar"), "contains space" );

# TEST
ok( !XML::LibXML::isValidName(""), "empty string" );

# TEST
ok( !XML::LibXML::isValidName(undef), "undef" );

# TEST
ok( !XML::LibXML::isValidName("foo<bar"), "contains less-than" );

# --- class method syntax ---

# TEST
ok( XML::LibXML->isValidName("foo"),
    "callable as class method" );

# --- consistency with createElement ---

# TEST
{
    my $doc = XML::LibXML::Document->new();
    my $el = eval { $doc->createElement("valid-name"); 1 };
    ok( $el && XML::LibXML::isValidName("valid-name"),
        "isValidName agrees with createElement on valid name" );
}

# TEST
{
    my $doc = XML::LibXML::Document->new();
    my $el = eval { $doc->createElement("1invalid"); 1 };
    ok( !$el && !XML::LibXML::isValidName("1invalid"),
        "isValidName agrees with createElement on invalid name" );
}
