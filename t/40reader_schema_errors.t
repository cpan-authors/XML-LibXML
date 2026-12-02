#!/usr/bin/perl -w
use strict;
use warnings;
use Test::More;

use XML::LibXML;

BEGIN {
    if (1000*$] < 5008) {
        plan skip_all => "Reader interface only supported in Perl >= 5.8";
        exit;
    } elsif (!XML::LibXML::HAVE_READER()) {
        plan skip_all => "Reader not supported in this libxml2 build";
        exit;
    } elsif (!XML::LibXML::HAVE_SCHEMAS()) {
        plan skip_all => "Schema support not available";
        exit;
    } else {
        plan tests => 6;
    }
    use_ok('XML::LibXML::Reader');
}

my $valid_xml = "test/relaxng/demo.xml";

# TEST
# RelaxNG file that does not exist
{
    eval {
        XML::LibXML::Reader->new(
            location => $valid_xml,
            RelaxNG  => "test/relaxng/nonexistent.rng",
        );
    };
    ok($@, "Reader->new dies on nonexistent RelaxNG file");
}

# TEST
# XSD file that does not exist
{
    eval {
        XML::LibXML::Reader->new(
            location => "test/schema/demo.xml",
            Schema   => "test/schema/nonexistent.xsd",
        );
    };
    ok($@, "Reader->new dies on nonexistent XSD file");
}

# TEST
# Invalid RelaxNG file (badschema.rng has no <start> element)
{
    eval {
        my $reader = XML::LibXML::Reader->new(
            location => $valid_xml,
            RelaxNG  => "test/relaxng/badschema.rng",
        );
        $reader->finish if $reader;
    };
    ok($@, "Reader->new dies on invalid RelaxNG file");
}

# TEST
# Invalid XSD file (badschema.xsd has a typo: xsd:sImpleType)
{
    eval {
        my $reader = XML::LibXML::Reader->new(
            location => "test/schema/demo.xml",
            Schema   => "test/schema/badschema.xsd",
        );
        $reader->finish if $reader;
    };
    ok($@, "Reader->new dies on invalid XSD file");
}

# TEST
# Error message from bad RelaxNG file is captured (not just stderr)
{
    my $err;
    eval {
        XML::LibXML::Reader->new(
            location => $valid_xml,
            RelaxNG  => "test/relaxng/nonexistent.rng",
        );
    };
    $err = $@;
    like($err, qr/RelaxNG|failed|error/i, "error message is informative for bad RelaxNG");
}
