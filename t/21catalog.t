
use strict;
use warnings;

use Test::More tests => 2;
use Config;
use File::Temp ();

use XML::LibXML;

# XML::LibXML->load_catalog( "example/catalog.xml" );

# the following document should not be able to get parsed
# if the catalog is not available

my $doc = XML::LibXML->new( catalog => "example/catalog.xml" )->parse_string(<<EOF);
<!DOCTYPE article
  PUBLIC "-//Perl//XML LibXML V4.1.2//EN"
  "http://axkit.org/xml-libxml/test.dtd">
<article>
<pubData>Something here</pubData>
<pubArticleID>12345</pubArticleID>
<pubDate>2001-04-01</pubDate>
<pubName>XML.com</pubName>
<section>Foo</section>
<lead>Here's some leading text</lead>
<rest>And here is the rest...</rest>
</article>
EOF

# TEST
ok($doc, 'Doc was parsed with catalog');

# GH #189: XML_DEBUG_CATALOG must not cause a fatal error.
# The env var activates libxml2 catalog debug output that is sent
# through the generic error channel.  It must not abort parsing.
{
    my $perl = $Config{perlpath};
    local $ENV{XML_DEBUG_CATALOG} = 1;
    my $tmp = File::Temp->new(SUFFIX => '.pl', UNLINK => 1);
    print $tmp <<'SCRIPT';
use XML::LibXML;
XML::LibXML->new(catalog => "example/catalog.xml")->parse_string(q{<!DOCTYPE article PUBLIC "-//Perl//XML LibXML V4.1.2//EN" "http://axkit.org/xml-libxml/test.dtd"><article><pubData>X</pubData><pubArticleID>1</pubArticleID><pubDate>2001-01-01</pubDate><pubName>T</pubName><section>S</section><lead>L</lead><rest>R</rest></article>}) or die "parse failed";
SCRIPT
    close $tmp;
    my $exit = system(
        { $perl } $perl,
        '-Iblib/lib', '-Iblib/arch',
        "$tmp",
    );
    # TEST
    is($exit, 0, 'XML_DEBUG_CATALOG does not cause fatal error (GH #189)');
}
