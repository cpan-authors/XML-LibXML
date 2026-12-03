
use strict;
use warnings;

use Test::More tests => 22;

use lib './t/lib';
use TestHelpers qw(slurp);

use XML::LibXML;

# TEST
ok(1, "Loaded");

my $dtdstr = slurp('example/test.dtd');

$dtdstr =~ s/\r//g;
$dtdstr =~ s/[\r\n]*$//;

# TEST
ok($dtdstr, "DTD String read");

{
    # parse a DTD from a SYSTEM ID
    my $dtd = XML::LibXML::Dtd->new('ignore', 'example/test.dtd');
    # TEST
    ok ($dtd, 'XML::LibXML::Dtd successful.');
    my $newstr = $dtd->toString();
    $newstr =~ s/\r//g;
    $newstr =~ s/^.*?\n//;
    $newstr =~ s/\n^.*\Z//m;
    # TEST
    is ($newstr, $dtdstr, 'DTD String same as new string.');
}

{
    # parse a DTD from a string
    my $dtd = XML::LibXML::Dtd->parse_string($dtdstr);
    # TEST
    ok ($dtd, '->parse_string');
}

{
    # validate with the DTD
    my $dtd = XML::LibXML::Dtd->parse_string($dtdstr);
    # TEST
    ok ($dtd, '->parse_string 2');
    my $xml = XML::LibXML->new->parse_file('example/article.xml');
    # TEST
    ok ($xml, 'parse the article.xml file');
    # TEST
    ok ($xml->is_valid($dtd), 'valid XML file');
    eval { $xml->validate($dtd) };
    # TEST
    ok ( !$@, 'Validates');
}

{
    # validate a bad document
    my $dtd = XML::LibXML::Dtd->parse_string($dtdstr);
    # TEST
    ok ($dtd, '->parse_string 3');
    my $xml = XML::LibXML->new->parse_file('example/article_bad.xml');
    # TEST
    ok(!$xml->is_valid($dtd), 'invalid XML');
    eval {
        $xml->validate($dtd);
    };
    # TEST
    ok ($@, '->validate throws an exception');

    my $parser = XML::LibXML->new(load_ext_dtd => 1);
    # TEST
    ok ($parser->validation(1), '->validation returns 1');
    # this one is OK as it's well formed (no DTD)

    eval{
        $parser->parse_file('example/article_bad.xml');
    };
    # TEST
    ok ($@, 'Threw an exception');
    eval {
        $parser->parse_file('example/article_internal_bad.xml');
    };
    # TEST
    ok ($@, 'Throw an exception 2');
}

# this test fails under XML-LibXML-1.00 with a segfault because the
# underlying DTD element in the C libxml library was freed twice

{
    my $parser = XML::LibXML->new();
    my $doc = $parser->parse_file('example/dtd.xml');
    my @a = $doc->getChildnodes;
    # TEST
    is (scalar(@a), 2, "Two child nodes");
}

##
# Tests for ticket 2021
eval {
    my $dtd = XML::LibXML::Dtd->new("","");
    # TEST
    ok (!defined($dtd), "XML::LibXML::Dtd not defined." );
    1;
} or do {
    # Apple has patched their libxml2 v2.9.13 so that xmlSAX2ResolveEntity
    # throws an exception using xmlSAX2ErrMemory for the code path followed for
    # a NULL URI. Since v2.9.yy upstream libxml2 has reworked the same code to
    # better handle these problem cases, but it still returns NULL, not an
    # exception. So this block really only applies on macOS with the system libs
    is($@, "parser error : xmlSAX2ResolveEntity\n",
       "XML::LibXML::Dtd throws an exception for a null URL");
};

{
    my $dtd = XML::LibXML::Dtd->new('', 'example/test.dtd');
    # TEST
    ok ($dtd, "XML::LibXML::Dtd->new working correctly");
}

# GH #71: validation(1) without load_ext_dtd should warn
{
    my $parser = XML::LibXML->new();
    $parser->validation(1);
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, $_[0] };

    eval { $parser->parse_string('<?xml version="1.0"?>'."\n"
        .'<!DOCTYPE root SYSTEM "does-not-exist.dtd">'."\n"
        .'<root/>') };

    # TEST
    ok(scalar(@warnings) > 0, "validation without load_ext_dtd emits a warning");

    # TEST
    like($warnings[0] || '', qr/validation requires load_ext_dtd/,
         "warning message mentions load_ext_dtd");

    # TEST
    ok(!$@, "parse succeeded (validation was silently skipped)");
}

# No warning when load_ext_dtd is enabled with validation
{
    my $parser = XML::LibXML->new();
    $parser->load_ext_dtd(1);
    $parser->validation(1);
    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, $_[0] };

    my $doc = $parser->parse_string(<<'EOF');
<?xml version='1.0'?>
<!DOCTYPE test [
 <!ELEMENT test (#PCDATA)>
]>
<test>text</test>
EOF

    # TEST
    is(scalar(@warnings), 0, "no warning when load_ext_dtd is enabled");
}
