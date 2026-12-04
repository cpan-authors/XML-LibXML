use strict;
use warnings;

use Test::More tests => 10;
use XML::LibXML;

# GH #311 — importNode/adoptNode leaked attribute nodes because
# xmlAddChild puts attributes in frag->properties, and xmlFreeNode
# for a fragment doesn't free properties.  The fix avoids a fragment
# for attributes entirely.

my $src = XML::LibXML->load_xml(string => '<r a="1" xmlns:ns="urn:test" ns:b="2"><e/></r>');
my $root = $src->documentElement;

{
    my $dst = XML::LibXML::Document->new;
    my $attr = $root->getAttributeNode('a');
    my $imported = $dst->importNode($attr);
    # TEST
    ok($imported, 'importNode returns an attribute');
    # TEST
    is($imported->nodeName, 'a', 'imported attribute name');
    # TEST
    is($imported->value, '1', 'imported attribute value');
    # TEST
    ok(!$imported->parentNode, 'imported attribute has no parent');

    my $elem = $dst->createElement('x');
    $elem->setAttributeNode($imported);
    # TEST
    is($elem->getAttribute('a'), '1', 'imported attr usable on target element');
}

{
    my $src2 = XML::LibXML->load_xml(string => '<r c="3"/>');
    my $dst = XML::LibXML::Document->new;
    my $attr = $src2->documentElement->getAttributeNode('c');
    my $adopted = $dst->adoptNode($attr);
    # TEST
    ok($adopted, 'adoptNode returns an attribute');
    # TEST
    is($adopted->nodeName, 'c', 'adopted attribute name');
    # TEST
    is($adopted->value, '3', 'adopted attribute value');
    # TEST
    ok(!$adopted->parentNode, 'adopted attribute has no parent');

    my $elem = $dst->createElement('y');
    $elem->setAttributeNode($adopted);
    # TEST
    is($elem->getAttribute('c'), '3', 'adopted attr usable on target element');
}
