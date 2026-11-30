#!/usr/bin/perl

use strict;
use warnings;

# GH #233: HTML parser errors should include line numbers in as_string output
# https://github.com/cpan-authors/XML-LibXML/issues/233

use Test::More;

if (! XML::LibXML::HAVE_STRUCT_ERRORS()) {
    plan skip_all => 'XML::LibXML does not have structured errors';
}
else {
    plan tests => 8;
}

use XML::LibXML;
use XML::LibXML::Error;

my $p = XML::LibXML->new();

my $html = "<html>\n<body>\n<p>text\n</p>\n<div><b>bad</i></div>\n</body>\n</html>";

my @warnings;
{
    local $SIG{__WARN__} = sub { push @warnings, $_[0] };
    eval { $p->parse_html_string($html, { recover => 1 }) };
}

SKIP:
{
    if (! @warnings) {
        skip('No warnings captured from HTML parse - possibly old libxml2', 6);
    }

    my $err = $warnings[0];

    if (! ref($err) or ! $err->isa('XML::LibXML::Error')) {
        skip('Warning is not an XML::LibXML::Error object', 6);
    }

    # Walk the chain to find the innermost (first) error
    my $first = $err;
    while ($first->_prev && ref($first->_prev)) {
        $first = $first->_prev;
    }

    # TEST
    is($first->{domain}, XML::LibXML::Error::XML_ERR_FROM_HTML(),
        'Error domain is HTML parser');

    # TEST
    ok(defined $first->line(), 'HTML error has a line number');

    # TEST
    ok($first->line() > 0, 'HTML error line number is positive');

    my $str = $first->as_string();

    # TEST
    like($str, qr/line \d+/, 'as_string includes line number for HTML errors');

    # TEST
    like($str, qr/HTML parser/, 'as_string identifies HTML parser domain');

    # XML parser errors preserve existing ":N:" format.  parse_string()
    # takes no options hash, so a malformed document dies with the error.
    eval { $p->parse_string("<root>\n<x>\n</y>\n</root>") };
    my $xml_err = $@;
    if (ref($xml_err) && $xml_err->isa('XML::LibXML::Error')) {
        while ($xml_err->_prev && ref($xml_err->_prev)) {
            $xml_err = $xml_err->_prev;
        }
    }
    else {
        undef $xml_err;
    }

    SKIP:
    {
        if (! $xml_err) {
            skip('No XML error object to compare', 1);
        }

        my $xml_str = $xml_err->as_string();
        # TEST
        like($xml_str, qr/:\d+:/, 'XML parser error retains file:line format');
    }
}

# libxml2 reports line 0 when the line is unknown; don't print "line 0:".
# Build the error objects by hand so the result doesn't depend on which
# errors a given libxml2 version emits with line 0.
foreach my $line (0, undef) {
    my $err = bless {
        domain  => XML::LibXML::Error::XML_ERR_FROM_HTML(),
        level   => XML::LibXML::Error::XML_ERR_ERROR(),
        line    => $line,
        message => "some HTML error\n",
    }, 'XML::LibXML::Error';

    my $label = defined $line ? '0' : 'undef';
    # TEST*2
    is($err->as_string(), "HTML parser error : some HTML error\n",
        "no line prefix when line is $label");
}
