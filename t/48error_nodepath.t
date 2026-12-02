#!/usr/bin/perl

use strict;
use warnings;

use Test::More;

use XML::LibXML;

if (XML::LibXML::HAVE_SCHEMAS()) {
    plan tests => 14;
} else {
    plan skip_all => 'XML Schema support not compiled';
}

my $schema_str = <<'SCHEMA';
<?xml version="1.0" encoding="UTF-8"?>
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="root">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="child" type="xs:integer"/>
      </xs:sequence>
    </xs:complexType>
  </xs:element>
</xs:schema>
SCHEMA

my $schema = XML::LibXML::Schema->new(string => $schema_str);

{
    my $doc = XML::LibXML->new->parse_string(
        '<root><child>not-an-integer</child></root>');
    eval { $schema->validate($doc) };
    my $err = $@;
    isa_ok($err, 'XML::LibXML::Error');
    # TEST
    is($err->nodename, 'child', 'nodename returns element name');
    # TEST
    is($err->nodepath, '/root/child', 'nodepath returns XPath to element');
}

{
    my $deep_schema_str = <<'SCHEMA';
<?xml version="1.0" encoding="UTF-8"?>
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="root">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="level1">
          <xs:complexType>
            <xs:sequence>
              <xs:element name="level2" type="xs:integer"/>
            </xs:sequence>
          </xs:complexType>
        </xs:element>
      </xs:sequence>
    </xs:complexType>
  </xs:element>
</xs:schema>
SCHEMA
    my $s = XML::LibXML::Schema->new(string => $deep_schema_str);
    my $d = XML::LibXML->new->parse_string(
        '<root><level1><level2>bad</level2></level1></root>');
    eval { $s->validate($d) };
    my $err = $@;
    # TEST
    is($err->nodename, 'level2', 'deep nesting: nodename is innermost element');
    # TEST
    is($err->nodepath, '/root/level1/level2', 'deep nesting: full XPath');
}

{
    my $ns_schema_str = <<'SCHEMA';
<?xml version="1.0" encoding="UTF-8"?>
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema"
           targetNamespace="http://example.com/ns"
           xmlns:ns="http://example.com/ns">
  <xs:element name="root">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="item" type="xs:integer"/>
      </xs:sequence>
    </xs:complexType>
  </xs:element>
</xs:schema>
SCHEMA
    my $s = XML::LibXML::Schema->new(string => $ns_schema_str);
    my $d = XML::LibXML->new->parse_string(
        '<ns:root xmlns:ns="http://example.com/ns"><ns:item>bad</ns:item></ns:root>');
    eval { $s->validate($d) };
    my $err = $@;
    # TEST
    is($err->nodename, 'item', 'namespaced element: nodename is local name');
    # TEST
    like($err->nodepath, qr{/\w+:root/\w+:item$},
         'namespaced element: nodepath includes prefix');
}

{
    eval { XML::LibXML->new->parse_string('<broken><') };
    my $err = $@;
    isa_ok($err, 'XML::LibXML::Error');
    # TEST
    ok(!defined($err->nodename), 'parser error: nodename is undef');
    # TEST
    ok(!defined($err->nodepath), 'parser error: nodepath is undef');
}

{
    my $dtd_doc = <<'XML';
<?xml version="1.0"?>
<!DOCTYPE root [
  <!ELEMENT root (child)>
  <!ELEMENT child (#PCDATA)>
]>
<root>
  <child>text</child>
  <bad>oops</bad>
</root>
XML
    my $p = XML::LibXML->new;
    $p->validation(1);
    $p->load_ext_dtd(1);
    eval { $p->parse_string($dtd_doc) };
    my $err = $@;
    # TEST
    ok(defined($err), 'DTD validation error raised');
}

{
    my $doc = XML::LibXML->new->parse_string(
        '<root><child>not-an-integer</child></root>');
    eval { $schema->validate($doc) };
    my $err = $@;
    # TEST
    like($err->as_string, qr/element child/,
         'as_string includes element name from nodename');
}

{
    my $multi_schema_str = <<'SCHEMA';
<?xml version="1.0" encoding="UTF-8"?>
<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema">
  <xs:element name="root">
    <xs:complexType>
      <xs:sequence>
        <xs:element name="item" type="xs:integer" maxOccurs="unbounded"/>
      </xs:sequence>
    </xs:complexType>
  </xs:element>
</xs:schema>
SCHEMA
    my $s = XML::LibXML::Schema->new(string => $multi_schema_str);
    my $d = XML::LibXML->new->parse_string(
        '<root><item>1</item><item>bad</item><item>3</item></root>');
    eval { $s->validate($d) };
    my $err = $@;
    # TEST
    is($err->nodename, 'item', 'sibling elements: nodename is item');
    # TEST
    is($err->nodepath, '/root/item[2]', 'sibling elements: XPath has position predicate');
}
