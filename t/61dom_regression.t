
use strict;
use warnings;

my $HAS_LEAKTRACE;
my $RUNNING_COVER;
BEGIN {
    $RUNNING_COVER = $INC{'Devel/Cover.pm'} ? 1 : 0;
    $HAS_LEAKTRACE = !$RUNNING_COVER && eval { require Test::LeakTrace; Test::LeakTrace->import('no_leaks_ok'); 1 };
}
use Test::More;

use XML::LibXML;

my $LEAK_TESTS = 15;
my $CORRECTNESS_TESTS = 29;

if ($HAS_LEAKTRACE) {
    plan tests => $LEAK_TESTS + $CORRECTNESS_TESTS;
}
else {
    plan tests => $CORRECTNESS_TESTS;
    diag $RUNNING_COVER
        ? 'Skipping leak tests: Devel::Cover makes Test::LeakTrace unreliable'
        : 'Skipping leak tests: Test::LeakTrace not installed';
}

# Prime one-time global caches outside leak-checked blocks.
{
    my $p = XML::LibXML->new;
    for (1 .. 3) {
        my $d = $p->parse_string('<root xmlns:ns="urn:test" ns:a="1"><child>text</child></root>');
        my $r = $d->documentElement;
        $r->cloneNode(1);
        $r->setAttribute('x', 'y');
        $r->removeAttribute('x');
        $r->appendTextChild('t', 'data');
        $r->firstChild->firstChild->setData('new');
        $r->toString;

        my $d2 = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $r2 = $d2->createElement('r2');
        $d2->setDocumentElement($r2);
        $r2->appendChild($d2->importNode($r->firstChild, 1));

        my $d3 = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $r3 = $d3->createElement('r3');
        $d3->setDocumentElement($r3);
        $r3->appendChild($d->documentElement->firstChild);

        my $frag = $d->createDocumentFragment;
        $frag->appendChild($d->createElement('f1'));
        $frag->appendChild($d->createElement('f2'));
        $r->appendChild($frag);

        eval { XML::LibXML->new->parse_string('<a/><b/>') };

        XML::LibXML::Element->new('standalone');
    }
}

#
# Part 1: Leak tests (require Test::LeakTrace)
#
SKIP: {
    skip 'Test::LeakTrace required for leak tests', $LEAK_TESTS
        if !$HAS_LEAKTRACE;

    # 1. Document create/destroy
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $root = $doc->createElement('root');
        $doc->setDocumentElement($root);
    } 'document create and destroy';

    # 2. appendChild same document
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $root = $doc->createElement('root');
        $doc->setDocumentElement($root);
        my $child = $doc->createElement('child');
        $root->appendChild($child);
    } 'appendChild within same document';

    # 3. removeChild
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $root = $doc->createElement('root');
        $doc->setDocumentElement($root);
        my $child = $doc->createElement('child');
        $root->appendChild($child);
        $root->removeChild($child);
    } 'removeChild';

    # 4. replaceChild same document
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<doc><old/></doc>');
        my $root = $doc->documentElement;
        my $old = $root->firstChild;
        my $new = $doc->createElement('new');
        $root->replaceChild($new, $old);
    } 'replaceChild same document';

    # 5. insertBefore same document
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<doc><ref/></doc>');
        my $root = $doc->documentElement;
        my $ref = $root->firstChild;
        my $new = $doc->createElement('new');
        $root->insertBefore($new, $ref);
    } 'insertBefore same document';

    # 6. setAttribute / removeAttribute
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<doc/>');
        my $root = $doc->documentElement;
        $root->setAttribute('key', 'value');
        $root->getAttribute('key');
        $root->removeAttribute('key');
    } 'setAttribute / removeAttribute cycle';

    # 7. Text node operations
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<doc>hello</doc>');
        my $text = $doc->documentElement->firstChild;
        $text->setData('world');
        $text->substringData(0, 3);
    } 'text node setData / substringData';

    # 8. parse_string
    # TEST
    no_leaks_ok {
        my $p = XML::LibXML->new;
        my $d = $p->parse_string('<root><child attr="v">text</child></root>');
    } 'parse_string';

    # 9. toString / serialize
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<root><child/></root>');
        $doc->documentElement->toString;
        $doc->serialize;
    } 'toString / serialize';

    # 10. cloneNode deep
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<root><child attr="v">text</child></root>');
        my $clone = $doc->documentElement->cloneNode(1);
    } 'cloneNode deep';

    # 11. document fragment
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $root = $doc->createElement('root');
        $doc->setDocumentElement($root);
        my $frag = $doc->createDocumentFragment;
        $frag->appendChild($doc->createElement('a'));
        $frag->appendChild($doc->createElement('b'));
        $root->appendChild($frag);
    } 'document fragment create and append';

    # 12. appendTextChild
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $root = $doc->createElement('root');
        $doc->setDocumentElement($root);
        $root->appendTextChild('item', 'content');
    } 'appendTextChild';

    # 13. setNamespace
    # TEST
    no_leaks_ok {
        my $doc = XML::LibXML->new->parse_string('<doc/>');
        my $root = $doc->documentElement;
        $root->setNamespace('http://example.com', 'ex', 1);
    } 'setNamespace';

    # 14. cross-document importNode
    # TEST
    no_leaks_ok {
        my $src = XML::LibXML->new->parse_string(
            '<doc xmlns:ns="urn:test" ns:a="1"><child>text</child></doc>');
        my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
        my $root = $dst->createElement('root');
        $dst->setDocumentElement($root);
        $root->appendChild($dst->importNode($src->documentElement->firstChild, 1));
    } 'cross-document importNode';

    # 15. standalone element (no document)
    # TEST
    no_leaks_ok {
        my $e = XML::LibXML::Element->new('standalone');
        $e->setAttribute('a', '1');
        my $child = XML::LibXML::Element->new('child');
        $e->appendChild($child);
        $e->toString;
    } 'standalone element without document';
}

#
# Part 2: DOM correctness regression tests
#

# --- Cross-document moves ---

# TEST
{
    my $d1 = XML::LibXML->new->parse_string('<d1><child attr="v">text</child></d1>');
    my $d2 = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $r2 = $d2->createElement('root');
    $d2->setDocumentElement($r2);

    my $child = $d1->documentElement->firstChild;
    $r2->appendChild($child);

    is($r2->firstChild->nodeName, 'child',
       'cross-doc appendChild: node name preserved');
}

# TEST
{
    my $d1 = XML::LibXML->new->parse_string('<d1><child attr="v">text</child></d1>');
    my $d2 = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $r2 = $d2->createElement('root');
    $d2->setDocumentElement($r2);

    $r2->appendChild($d1->documentElement->firstChild);

    is($r2->firstChild->getAttribute('attr'), 'v',
       'cross-doc appendChild: attribute preserved');
}

# TEST
{
    my $d1 = XML::LibXML->new->parse_string('<d1><child>text</child></d1>');
    my $d2 = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $r2 = $d2->createElement('root');
    $d2->setDocumentElement($r2);

    $r2->appendChild($d1->documentElement->firstChild);

    is($r2->firstChild->textContent, 'text',
       'cross-doc appendChild: text content preserved');
}

# TEST
{
    my $d1 = XML::LibXML->new->parse_string('<d1><child attr="v">text</child></d1>');
    my $d2 = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $r2 = $d2->createElement('root');
    $d2->setDocumentElement($r2);

    $r2->appendChild($d1->documentElement->firstChild);

    undef $d1;
    is($r2->firstChild->getAttribute('attr'), 'v',
       'cross-doc appendChild: attribute survives source doc destruction');
}

# --- importNode correctness ---

# TEST
{
    my $src = XML::LibXML->new->parse_string(
        '<doc><parent><a/><b/><c/></parent></doc>');
    my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $dst->createElement('root');
    $dst->setDocumentElement($root);

    my $imported = $dst->importNode($src->documentElement->firstChild, 1);
    $root->appendChild($imported);

    my @children = $root->firstChild->childNodes;
    is(scalar @children, 3,
       'importNode deep: all children imported');
}

# TEST
{
    my $src = XML::LibXML->new->parse_string(
        '<doc><parent><a/><b/><c/></parent></doc>');
    my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $dst->createElement('root');
    $dst->setDocumentElement($root);

    my $imported = $dst->importNode($src->documentElement->firstChild, 1);
    $root->appendChild($imported);

    my @names = map { $_->nodeName } $root->firstChild->childNodes;
    is_deeply(\@names, ['a', 'b', 'c'],
       'importNode deep: child names preserved in order');
}

# TEST
{
    my $src = XML::LibXML->new->parse_string(
        '<doc><node a="1" b="2" c="3"/></doc>');
    my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $dst->createElement('root');
    $dst->setDocumentElement($root);

    my $imported = $dst->importNode($src->documentElement->firstChild, 1);
    $root->appendChild($imported);

    my $n = $root->firstChild;
    is($n->getAttribute('a'), '1', 'importNode: attr a preserved');
}

# TEST
{
    my $src = XML::LibXML->new->parse_string(
        '<doc><node a="1" b="2" c="3"/></doc>');
    my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $dst->createElement('root');
    $dst->setDocumentElement($root);

    my $imported = $dst->importNode($src->documentElement->firstChild, 1);
    $root->appendChild($imported);

    my $n = $root->firstChild;
    is($n->getAttribute('b'), '2', 'importNode: attr b preserved');
}

# TEST
{
    my $src = XML::LibXML->new->parse_string(
        '<doc><node a="1" b="2" c="3"/></doc>');
    my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $dst->createElement('root');
    $dst->setDocumentElement($root);

    my $imported = $dst->importNode($src->documentElement->firstChild, 1);
    $root->appendChild($imported);

    my $n = $root->firstChild;
    is($n->getAttribute('c'), '3', 'importNode: attr c preserved');
}

# TEST
{
    my $src = XML::LibXML->new->parse_string(
        '<doc><node>text before<!-- comment -->text after</node></doc>');
    my $dst = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $dst->createElement('root');
    $dst->setDocumentElement($root);

    my $imported = $dst->importNode($src->documentElement->firstChild, 1);
    $root->appendChild($imported);

    my @types = map { $_->nodeType } $root->firstChild->childNodes;
    is_deeply(\@types, [
        XML::LibXML::XML_TEXT_NODE,
        XML::LibXML::XML_COMMENT_NODE,
        XML::LibXML::XML_TEXT_NODE,
    ], 'importNode: mixed text/comment children preserved');
}

# --- addSibling correctness ---

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><a/><b/></doc>');
    my $root = $doc->documentElement;
    my $b = ($root->childNodes)[1];
    my $c = $doc->createElement('c');
    $b->addSibling($c);

    my @names = map { $_->nodeName } $root->childNodes;
    is_deeply(\@names, ['a', 'b', 'c'],
       'addSibling after last child: order correct');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><a/><b/></doc>');
    my $root = $doc->documentElement;
    my $a = $root->firstChild;
    my $c = $doc->createElement('c');
    $a->addSibling($c);

    my @names = map { $_->nodeName } $root->childNodes;
    is_deeply(\@names, ['a', 'b', 'c'],
       'addSibling appends to end of sibling list');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><a/></doc>');
    my $root = $doc->documentElement;
    my $a = $root->firstChild;
    my $b = $doc->createElement('b');
    $a->addSibling($b);

    is($root->lastChild->nodeName, 'b',
       'addSibling: parent lastChild updated');
}

# --- replaceChild correctness ---

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><a/><old/><c/></doc>');
    my $root = $doc->documentElement;
    my $old = ($root->childNodes)[1];
    my $new = $doc->createElement('new');
    $root->replaceChild($new, $old);

    my @names = map { $_->nodeName } $root->childNodes;
    is_deeply(\@names, ['a', 'new', 'c'],
       'replaceChild: position preserved');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><only/></doc>');
    my $root = $doc->documentElement;
    my $only = $root->firstChild;
    my $new = $doc->createElement('replacement');
    $root->replaceChild($new, $only);

    is($root->firstChild->nodeName, 'replacement',
       'replaceChild single child: firstChild updated');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><only/></doc>');
    my $root = $doc->documentElement;
    my $only = $root->firstChild;
    my $new = $doc->createElement('replacement');
    $root->replaceChild($new, $only);

    is($root->lastChild->nodeName, 'replacement',
       'replaceChild single child: lastChild updated');
}

# --- insertBefore correctness ---

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><b/><c/></doc>');
    my $root = $doc->documentElement;
    my $b = $root->firstChild;
    my $a = $doc->createElement('a');
    $root->insertBefore($a, $b);

    my @names = map { $_->nodeName } $root->childNodes;
    is_deeply(\@names, ['a', 'b', 'c'],
       'insertBefore first child: order correct');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string('<doc><b/><c/></doc>');
    my $root = $doc->documentElement;
    my $b = $root->firstChild;
    my $a = $doc->createElement('a');
    $root->insertBefore($a, $b);

    is($root->firstChild->nodeName, 'a',
       'insertBefore first child: firstChild updated');
}

# --- Document fragment correctness ---

# TEST
{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $doc->createElement('root');
    $doc->setDocumentElement($root);

    my $frag = $doc->createDocumentFragment;
    $frag->appendChild($doc->createElement('a'));
    $frag->appendChild($doc->createElement('b'));
    $frag->appendChild($doc->createElement('c'));
    $root->appendChild($frag);

    my @names = map { $_->nodeName } $root->childNodes;
    is_deeply(\@names, ['a', 'b', 'c'],
       'fragment appendChild: all children transferred');
}

# TEST
{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $root = $doc->createElement('root');
    $doc->setDocumentElement($root);
    $root->appendChild($doc->createElement('existing'));

    my $frag = $doc->createDocumentFragment;
    $frag->appendChild($doc->createElement('a'));
    $frag->appendChild($doc->createElement('b'));
    $root->appendChild($frag);

    is($root->lastChild->nodeName, 'b',
       'fragment appendChild: lastChild is last fragment child');
}

# --- Deep clone correctness ---

# TEST
{
    my $doc = XML::LibXML->new->parse_string(
        '<root a="1"><child b="2"><grandchild>text</grandchild></child></root>');
    my $clone = $doc->documentElement->cloneNode(1);

    is($clone->firstChild->firstChild->textContent, 'text',
       'deep clone: grandchild text preserved');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string(
        '<root a="1"><child b="2"/></root>');
    my $clone = $doc->documentElement->cloneNode(1);

    is($clone->getAttribute('a'), '1',
       'deep clone: root attribute preserved');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string(
        '<root a="1"><child b="2"/></root>');
    my $clone = $doc->documentElement->cloneNode(1);

    is($clone->firstChild->getAttribute('b'), '2',
       'deep clone: child attribute preserved');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string(
        '<root a="1"><child b="2"/></root>');
    my $clone = $doc->documentElement->cloneNode(1);

    $clone->setAttribute('a', 'modified');
    is($doc->documentElement->getAttribute('a'), '1',
       'deep clone: modifying clone does not affect original');
}

# --- Namespace correctness after operations ---

# TEST
{
    my $doc = XML::LibXML->new->parse_string(
        '<doc xmlns:ns="urn:test"><ns:child ns:attr="v"/></doc>');
    my $clone = $doc->documentElement->firstChild->cloneNode(1);

    is($clone->namespaceURI, 'urn:test',
       'cloneNode: namespace URI preserved on clone');
}

# TEST
{
    my $doc = XML::LibXML->new->parse_string(
        '<doc xmlns:ns="urn:test"><ns:child ns:attr="v"/></doc>');
    my $clone = $doc->documentElement->firstChild->cloneNode(1);

    is($clone->getAttributeNS('urn:test', 'attr'), 'v',
       'cloneNode: namespaced attribute preserved on clone');
}

# --- Serialization round-trip ---

# TEST
{
    my $xml = '<root xmlns:p="urn:p" p:a="1"><p:child>text</p:child></root>';
    my $doc = XML::LibXML->new->parse_string($xml);
    my $serial = $doc->documentElement->toString;
    my $doc2 = XML::LibXML->new->parse_string($serial);

    is($doc2->documentElement->getAttributeNS('urn:p', 'a'), '1',
       'round-trip: namespaced attribute survives serialize/reparse');
}

# TEST
{
    my $xml = '<root xmlns:p="urn:p" p:a="1"><p:child>text</p:child></root>';
    my $doc = XML::LibXML->new->parse_string($xml);
    my $serial = $doc->documentElement->toString;
    my $doc2 = XML::LibXML->new->parse_string($serial);

    is($doc2->documentElement->firstChild->namespaceURI, 'urn:p',
       'round-trip: child namespace survives serialize/reparse');
}

# --- ProxyNode leak counter ---

# TEST
{
    {
        my $doc = XML::LibXML->new->parse_string('<root><child/></root>');
        my $root = $doc->documentElement;
        my $child = $root->firstChild;
    }
    is(scalar(XML::LibXML::_leaked_nodes()), 0,
       'no leaked proxy nodes after basic parse/traverse');
}
