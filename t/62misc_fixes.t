use strict;
use warnings;
use Test::More tests => 20;
use XML::LibXML;

# --- createDTD: guard against NULL from xmlNewDtd ---
# (The NULL-deref fix can't be triggered from Perl without OOM, but we
# verify the method still works correctly after the guard was moved.)
{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');

    # TEST
    my $dtd = $doc->createDTD('root', '-//Test//DTD Test//EN', 'test.dtd');
    ok(defined $dtd, 'createDTD returns a DTD node');

    # TEST
    isa_ok($dtd, 'XML::LibXML::Dtd');

    # TEST
    is($dtd->getName, 'root', 'DTD name is correct');

    # TEST
    is($dtd->systemId, 'test.dtd', 'DTD systemId is correct');

    # TEST
    is($dtd->publicId, '-//Test//DTD Test//EN', 'DTD publicId is correct');
}

# --- Namespace::unique_key: memory leak regression ---
# (The fix adds xmlFree(key) — verify unique_key still returns correct
# values after repeated calls, and that the returned strings are stable.)
{
    my $ns_a = XML::LibXML::Namespace->new('http://example.com/a', 'a');
    my $ns_b = XML::LibXML::Namespace->new('http://example.com/b', 'b');

    my $key_a1 = $ns_a->unique_key;
    my $key_a2 = $ns_a->unique_key;
    my $key_b  = $ns_b->unique_key;

    # TEST
    is($key_a1, $key_a2, 'unique_key returns same value on repeated calls');

    # TEST
    isnt($key_a1, $key_b, 'different namespaces have different keys');

    # TEST
    like($key_a1, qr/\|/, 'unique_key contains separator');

    # TEST
    is($key_a1, 'a|http://example.com/a', 'unique_key format is prefix|URI');

    # Stress test: call unique_key many times to expose the leak under
    # memory checkers (ASan/valgrind).
    for (1..1000) {
        $ns_a->unique_key;
        $ns_b->unique_key;
    }

    # TEST
    pass('unique_key survives 1000 iterations without crash');
}

# --- addNewChild: use xmlAddChild instead of hand-rolled linkage ---
{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $doc->createElement('root');
    $doc->setDocumentElement($root);

    # Basic addNewChild
    my $child1 = $root->addNewChild(undef, 'child1');

    # TEST
    ok(defined $child1, 'addNewChild returns a node');

    # TEST
    isa_ok($child1, 'XML::LibXML::Element');

    # TEST
    is($child1->nodeName, 'child1', 'addNewChild node has correct name');

    # TEST
    is($child1->parentNode->nodeName, 'root', 'addNewChild sets parent correctly');

    # Multiple children maintain order
    my $child2 = $root->addNewChild(undef, 'child2');
    my $child3 = $root->addNewChild(undef, 'child3');
    my @children = $root->childNodes;

    # TEST
    is(scalar @children, 3, 'three children added');

    # TEST
    is($children[0]->nodeName, 'child1', 'first child is child1');

    # TEST
    is($children[1]->nodeName, 'child2', 'second child is child2');

    # TEST
    is($children[2]->nodeName, 'child3', 'third child is child3');

    # addNewChild with namespace
    my $ns_child = $root->addNewChild('http://example.com/ns', 'ns:item');

    # TEST
    ok(defined $ns_child, 'addNewChild with namespace returns a node');

    # TEST
    is($ns_child->namespaceURI, 'http://example.com/ns',
       'addNewChild sets namespace URI correctly');
}
