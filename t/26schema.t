# $Id$

##
# Testcases for the XML Schema interface
#

use strict;
use warnings;

use lib './t/lib';
use TestHelpers qw(slurp);

use Test::More;

use XML::LibXML;

if ( XML::LibXML::LIBXML_VERSION >= 20510 ) {
    plan tests => 22;
}
else {
    plan skip_all => 'No Schema Support compiled.';
}

my $xmlparser = XML::LibXML->new();

my $file         = "test/schema/schema.xsd";
my $badfile      = "test/schema/badschema.xsd";
my $validfile    = "test/schema/demo.xml";
my $invalidfile  = "test/schema/invaliddemo.xml";
my $netfile      = "test/schema/net.xsd";


# 1 parse schema from a file
{
    my $rngschema = XML::LibXML::Schema->new( location => $file );
    # TEST
    ok ( $rngschema, 'Good XML::LibXML::Schema was initialised' );

    eval { $rngschema = XML::LibXML::Schema->new( location => $badfile ); };
    # TEST
    ok( $@, 'Bad XML::LibXML::Schema throws an exception.' );
}

# 2 parse schema from a string
{
    my $string = slurp($file);

    my $rngschema = XML::LibXML::Schema->new( string => $string );
    # TEST
    ok ( $rngschema, 'RNG Schema initialized from string.' );

    $string = slurp($badfile);
    eval { $rngschema = XML::LibXML::Schema->new( string => $string ); };
    # TEST
    ok( $@, 'Bad string schema throws an excpetion.' );
}

# 3 validate a document
{
    my $doc       = $xmlparser->parse_file( $validfile );
    my $rngschema = XML::LibXML::Schema->new( location => $file );

    my $valid = 0;
    eval { $valid = $rngschema->validate( $doc ); };
    # TEST
    is( $valid, 0, 'validate() returns 0 to indicate validity of valid file.' );

    $doc       = $xmlparser->parse_file( $invalidfile );
    $valid     = 0;
    eval { $valid = $rngschema->validate( $doc ); };
    # TEST
    ok ( $@, 'Invalid file throws an excpetion.');
}

# 4 validate a node
{
    my $doc = $xmlparser->load_xml(string => <<'EOF');
<shiporder orderid="889923">
  <orderperson>John Smith</orderperson>
  <shipto>
    <name>Ola Nordmann</name>
  </shipto>
</shiporder>
EOF

    my $schema = XML::LibXML::Schema->new(string => <<'EOF');
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="shiporder">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="orderperson" type="xs:string"/>
        <xs:element ref="shipto"/>
      </xs:sequence>
      <xs:attribute name="orderid" type="xs:string" use="required"/>
    </xs:complexType>
  </xs:element>
  <xs:element name="shipto">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="name" type="xs:string"/>
      </xs:sequence>
    </xs:complexType>
  </xs:element>
</xs:schema>
EOF

    my $nodelist = $doc->findnodes('/shiporder/shipto');
    my $result = 1;
    eval { $result = $schema->validate($nodelist->get_node(1)); };
    # TEST
    is( $@, '', 'validate() with element doesn\'t throw' );
    # TEST
    is( $result, 0, 'validate() with element returns 0' );
}

# 5 check that no_network => 1 works
{
    my $schema = eval { XML::LibXML::Schema->new( location => $netfile, no_network => 1 ) };
    # TEST
    like( $@, qr{Attempt to load network entity}, 'Schema from file location with external import and no_network => 1 throws an exception.' );
    # TEST
    ok( !defined $schema, 'Schema from file location with external import and no_network => 1 is not loaded.' );
}
{
    my $schema = eval { XML::LibXML::Schema->new( string => <<'EOF', no_network => 1 ) };
<?xml version="1.0" encoding="UTF-8"?>
<xsd:schema xmlns:xsd="http://www.w3.org/2001/XMLSchema">
  <xsd:import namespace="http://example.com/namespace" schemaLocation="http://example.com/xml.xsd"/>
</xsd:schema>
EOF
    # TEST
    like( $@, qr{Attempt to load network entity}, 'Schema from buffer with external import and no_network => 1 throws an exception.' );
    # TEST
    ok( !defined $schema, 'Schema from buffer with external import and no_network => 1 is not loaded.' );
}

# 6 validate a DocumentFragment (GH #242 / RT #122293)
{
    my $schema = XML::LibXML::Schema->new(string => <<'EOF');
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="a" type="xs:string"/>
</xs:schema>
EOF

    my $frag = XML::LibXML::DocumentFragment->new;
    my $el = XML::LibXML::Element->new("a");
    $el->appendText("hi");
    $frag->appendChild($el);

    my $result = 1;
    eval { $result = $schema->validate($frag); };
    # TEST
    is( $@, '', 'validate() with DocumentFragment doesn\'t throw' );
    # TEST
    is( $result, 0, 'validate() with DocumentFragment returns 0' );

    my $bad_frag = XML::LibXML::DocumentFragment->new;
    my $bad_el = XML::LibXML::Element->new("a");
    $bad_el->setAttribute("bogus", "attr");
    $bad_el->appendText("hi");
    $bad_frag->appendChild($bad_el);

    eval { $schema->validate($bad_frag); };
    # TEST
    ok( $@, 'validate() with invalid DocumentFragment throws' );
}

# 7 validate rejects unsupported node types with clear message
{
    my $schema = XML::LibXML::Schema->new(string => <<'EOF');
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="a" type="xs:string"/>
</xs:schema>
EOF

    my $text = XML::LibXML::Text->new("hello");
    eval { $schema->validate($text); };
    # TEST
    like( $@, qr{validate expects a Document, DocumentFragment, or Element node},
          'validate() with text node gives descriptive error' );
}

# 8 every top-level element of a DocumentFragment is validated
{
    my $schema = XML::LibXML::Schema->new(string => <<'EOF');
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="a" type="xs:string"/>
</xs:schema>
EOF
    my $parser = XML::LibXML->new;

    my $frag = $parser->parse_balanced_chunk('<a>one</a> <!-- c --> <a>two</a>');
    my $result = eval { $schema->validate($frag) };
    # TEST
    is( $result, 0, 'fragment with several valid elements validates' );
    # TEST
    is( scalar( () = $frag->childNodes ), 5, 'validate() leaves the fragment untouched' );

    $frag = $parser->parse_balanced_chunk('<a>ok</a><zzz bogus="1"/>');
    eval { $schema->validate($frag) };
    # TEST
    like( $@, qr{zzz}, 'invalid element after a valid one is reported' );

    eval { $schema->validate( XML::LibXML::DocumentFragment->new ) };
    # TEST
    like( $@, qr{no document element}, 'fragment without elements fails' );
}

# 9 identity-constraint errors on a fragment (crashed when the fragment was
# cast to xmlDoc, because libxml2 reads doc->URL when reporting them)
{
    my $schema = XML::LibXML::Schema->new(string => <<'EOF');
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="r">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="k" maxOccurs="unbounded">
          <xs:complexType><xs:attribute name="id"/></xs:complexType>
        </xs:element>
        <xs:element name="ref" maxOccurs="unbounded">
          <xs:complexType><xs:attribute name="to"/></xs:complexType>
        </xs:element>
      </xs:sequence>
    </xs:complexType>
    <xs:key name="K"><xs:selector xpath="k"/><xs:field xpath="@id"/></xs:key>
    <xs:keyref name="R" refer="K"><xs:selector xpath="ref"/><xs:field xpath="@to"/></xs:keyref>
  </xs:element>
</xs:schema>
EOF
    my $parser = XML::LibXML->new;

    my $frag = $parser->parse_balanced_chunk(qq{<r>\n<k id="a"/>\n<ref to="nope"/>\n</r>});
    eval { $schema->validate($frag) };
    # TEST
    like( $@, qr{No match found for key-sequence}, 'keyref error in fragment is reported' );

    $frag = $parser->parse_balanced_chunk(qq{<r><k id="a"/><ref to="a"/></r>});
    my $result = eval { $schema->validate($frag) };
    # TEST
    is( $result, 0, 'fragment satisfying keyref validates' );
}
