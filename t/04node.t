# -*- cperl -*-
# $Id$

##
# this test checks the DOM Node interface of XML::LibXML
# it relies on the success of t/01basic.t and t/02parse.t

# it will ONLY test the DOM capabilities as specified in DOM Level3
# XPath tests should be done in another test file

# since all tests are run on a preparsed

use Test::More tests => 256;

use XML::LibXML;
use XML::LibXML::Common qw(:libxml);
use strict;
use warnings;
my $xmlstring = q{<foo>bar<foobar/><bar foo="foobar"/><!--foo--><![CDATA[&foo bar]]></foo>};

my $parser = XML::LibXML->new();
my $doc    = $parser->parse_string( $xmlstring );

# 1   Standalone Without NameSpaces
# 1.1 Node Attributes

{
    my $node = $doc->documentElement;
    my $rnode;

    # TEST

    ok($node, ' TODO : Add test name');
    # TEST
    is($node->nodeType, XML_ELEMENT_NODE, ' TODO : Add test name');
    # TEST
    is($node->nodeName, "foo", ' TODO : Add test name');
    # TEST
    ok(!defined( $node->nodeValue ), ' TODO : Add test name');
    # TEST
    ok($node->hasChildNodes, ' TODO : Add test name');
    # TEST
    is($node->textContent, "bar&foo bar", ' TODO : Add test name');

    {
        my @children = $node->childNodes;
        # TEST
        is( scalar @children, 5, ' TODO : Add test name' );
        # TEST
        is( $children[0]->nodeType, XML_TEXT_NODE, ' TODO : Add test name' );
        # TEST
        is( $children[0]->nodeValue, "bar", ' TODO : Add test name' );
        # TEST
        is( $children[4]->nodeType, XML_CDATA_SECTION_NODE, ' TODO : Add test name' );
        # TEST
        is( $children[4]->nodeValue, "&foo bar", ' TODO : Add test name' );

        my $fc = $node->firstChild;
        # TEST
        ok( $fc, ' TODO : Add test name' );
        # TEST
        ok( $fc->isSameNode($children[0]), ' TODO : Add test name');
        # TEST
        ok( $fc->baseURI =~ /unknown-/, ' TODO : Add test name' );

        my $od = $fc->ownerDocument;
        # TEST
        ok( $od, ' TODO : Add test name' );
        # TEST
        ok( $od->isSameNode($doc), ' TODO : Add test name');

        my $xc = $fc->nextSibling;
        # TEST
        ok( $xc, ' TODO : Add test name' );
        # TEST
        ok( $xc->isSameNode($children[1]), ' TODO : Add test name' );

        $fc = $node->lastChild;
        # TEST
        ok( $fc, ' TODO : Add test name' );
        # TEST
        ok( $fc->isSameNode($children[4]), ' TODO : Add test name');

        $xc = $fc->previousSibling;
        # TEST
        ok( $xc, ' TODO : Add test name' );
        # TEST
        ok( $xc->isSameNode($children[3]), ' TODO : Add test name' );
        $rnode = $xc;

        $xc = $fc->parentNode;
        # TEST
        ok( $xc, ' TODO : Add test name' );
        # TEST
        ok( $xc->isSameNode($node), ' TODO : Add test name' );

        $xc = $children[2];
        {
            # 1.2 Attribute Node
            # TEST
            ok( $xc->hasAttributes, ' TODO : Add test name' );
            my $attributes = $xc->attributes;
            # TEST
            ok( $attributes, ' TODO : Add test name' );
            # TEST
            is( ref($attributes), "XML::LibXML::NamedNodeMap", ' TODO : Add test name' );
            # TEST
            is( $attributes->length, 1, ' TODO : Add test name' );
            my $attr = $attributes->getNamedItem("foo");

            # TEST

            ok( $attr, ' TODO : Add test name' );
            # TEST
            is( $attr->nodeType, XML_ATTRIBUTE_NODE, ' TODO : Add test name' );
            # TEST
            is( $attr->nodeName, "foo", ' TODO : Add test name' );
            # TEST
            is( $attr->nodeValue, "foobar", ' TODO : Add test name' );
            # TEST
            is( $attr->hasChildNodes, 0, ' TODO : Add test name');
        }

        {
            my @attributes = $xc->attributes;
            # TEST
            is( scalar( @attributes ), 1, ' TODO : Add test name' );
        }

        # 1.2 Node Cloning
        {
            my $cnode  = $doc->createElement("foo");
	    $cnode->setAttribute('aaa','AAA');
	    $cnode->setAttributeNS('http://ns','x:bbb','BBB');
            my $c1node = $doc->createElement("bar");
            $cnode->appendChild( $c1node );

            my $xnode = $cnode->cloneNode(0);
            # TEST
            ok( $xnode, ' TODO : Add test name' );
            # TEST
            is( $xnode->nodeName, "foo", ' TODO : Add test name' );
            # TEST
            ok( ! $xnode->hasChildNodes, ' TODO : Add test name' );
	    # TEST
	    is( $xnode->getAttribute('aaa'),'AAA', ' TODO : Add test name' );
	    # TEST
	    is( $xnode->getAttributeNS('http://ns','bbb'),'BBB', ' TODO : Add test name' );

            $xnode = $cnode->cloneNode(1);
            # TEST
            ok( $xnode, ' TODO : Add test name' );
            # TEST
            is( $xnode->nodeName, "foo", ' TODO : Add test name' );
            # TEST
            ok( $xnode->hasChildNodes, ' TODO : Add test name' );
	    # TEST
	    is( $xnode->getAttribute('aaa'),'AAA', ' TODO : Add test name' );
	    # TEST
	    is( $xnode->getAttributeNS('http://ns','bbb'),'BBB', ' TODO : Add test name' );

            my @cn = $xnode->childNodes;
            # TEST
            ok( @cn, ' TODO : Add test name' );
            # TEST
            is( scalar(@cn), 1, ' TODO : Add test name');
            # TEST
            is( $cn[0]->nodeName, "bar", ' TODO : Add test name' );
            # TEST
            ok( !$cn[0]->isSameNode( $c1node ), ' TODO : Add test name' );

            # clone namespaced elements
            my $nsnode = $doc->createElementNS( "fooNS", "foo:bar" );

            my $cnsnode = $nsnode->cloneNode(0);
            # TEST
            is( $cnsnode->nodeName, "foo:bar", ' TODO : Add test name' );
            # TEST
            ok( $cnsnode->localNS(), ' TODO : Add test name' );
            # TEST
            is( $cnsnode->namespaceURI(), 'fooNS', ' TODO : Add test name' );

            # clone namespaced elements (recursive)
            my $c2nsnode = $nsnode->cloneNode(1);
            # TEST
            is( $c2nsnode->toString(), $nsnode->toString(), ' TODO : Add test name' );
        }

        # 1.3 Node Value
        my $string2 = "<foo>bar<tag>foo</tag></foo>";
        {
            my $doc2 = $parser->parse_string( $string2 );
            my $root = $doc2->documentElement;
            # TEST
            ok( ! defined($root->nodeValue), ' TODO : Add test name' );
            # TEST
            is( $root->textContent, "barfoo", ' TODO : Add test name');
        }
    }

    {
        my $children = $node->childNodes;
        # TEST
        ok( defined $children, ' TODO : Add test name' );
        # TEST
        is( ref($children), "XML::LibXML::NodeList", ' TODO : Add test name' );
    }

    # 2. (Child) Node Manipulation

    # 2.1 Valid Operations

    {
        # 2.1.1 Single Node

        my $inode = $doc->createElement("kungfoo"); # already tested
        my $jnode = $doc->createElement("kungfoo");
        my $xn = $node->insertBefore($inode, $rnode);
        # TEST
        ok( $xn, ' TODO : Add test name' );
        # TEST
        ok( $xn->isSameNode($inode), ' TODO : Add test name' );


        $node->insertBefore( $jnode, undef );
        my @ta  = $node->childNodes();
        $xn = pop @ta;
        # TEST
        ok( $xn->isSameNode( $jnode ), ' TODO : Add test name' );
        $jnode->unbindNode;

        my @cn = $node->childNodes;
        # TEST
        is(scalar(@cn), 6, ' TODO : Add test name');
        # TEST
        ok( $cn[3]->isSameNode($inode), ' TODO : Add test name' );

        $xn = $node->removeChild($inode);
        # TEST
        ok($xn, ' TODO : Add test name');
        # TEST
        ok($xn->isSameNode($inode), ' TODO : Add test name');

        @cn = $node->childNodes;
        # TEST
        is(scalar(@cn), 5, ' TODO : Add test name');
        # TEST
        ok( $cn[3]->isSameNode($rnode), ' TODO : Add test name' );

        $xn = $node->appendChild($inode);
        # TEST
        ok($xn, ' TODO : Add test name');
        # TEST
        ok($xn->isSameNode($inode), ' TODO : Add test name');
        # TEST
        ok($xn->isSameNode($node->lastChild), ' TODO : Add test name');

        $xn = $node->removeChild($inode);
        # TEST
        ok($xn, ' TODO : Add test name');
        # TEST
        ok($xn->isSameNode($inode), ' TODO : Add test name');
        # TEST
        ok($cn[-1]->isSameNode($node->lastChild), ' TODO : Add test name');

        $xn = $node->replaceChild( $inode, $rnode );
        # TEST
        ok($xn, ' TODO : Add test name');
        # TEST
        ok($xn->isSameNode($rnode), ' TODO : Add test name');

        my @cn2 = $node->childNodes;
        # TEST
        is(scalar(@cn), 5, ' TODO : Add test name');
        # TEST
        ok( $cn2[3]->isSameNode($inode), ' TODO : Add test name' );
    }

    {
        # insertAfter Tests
        my $anode = $doc->createElement("a");
        my $bnode = $doc->createElement("b");
        my $cnode = $doc->createElement("c");
        my $dnode = $doc->createElement("d");

        $anode->insertAfter( $bnode, undef );
        # TEST
        is( $anode->toString(), '<a><b/></a>', ' TODO : Add test name' );

        $anode->insertAfter( $dnode, undef );
        # TEST
        is( $anode->toString(), '<a><b/><d/></a>', ' TODO : Add test name' );

        $anode->insertAfter( $cnode, $bnode );
        # TEST
        is( $anode->toString(), '<a><b/><c/><d/></a>', ' TODO : Add test name' );

    }

    {
        my ($inode, $jnode );

        $inode = $doc->createElement("kungfoo"); # already tested
        $jnode = $doc->createElement("foobar");

        my $xn = $inode->insertBefore( $jnode, undef);
        # TEST
        ok( $xn, ' TODO : Add test name' );
        # TEST
        ok( $xn->isSameNode( $jnode ), ' TODO : Add test name' );
    }

    {
        # 2.1.2 Document Fragment

        my @cn   = $doc->documentElement->childNodes;
        my $rnode= $doc->documentElement;

        my $frag = $doc->createDocumentFragment;
        my $node1= $doc->createElement("kung");
        my $node2= $doc->createElement("foo");

        $frag->appendChild($node1);
        $frag->appendChild($node2);

        my $xn = $node->appendChild( $frag );
        # TEST
        ok($xn, ' TODO : Add test name');
        my @cn2 = $node->childNodes;
        # TEST
        is(scalar(@cn2), 7, ' TODO : Add test name');
        # TEST
        ok($cn2[-1]->isSameNode($node2), ' TODO : Add test name');
        # TEST
        ok($cn2[-2]->isSameNode($node1), ' TODO : Add test name');

        $frag->appendChild( $node1 );
        $frag->appendChild( $node2 );

        @cn2 = $node->childNodes;
        # TEST
        is(scalar(@cn2), 5, ' TODO : Add test name');

        $xn = $node->replaceChild( $frag, $cn[3] );
        # TEST
        ok($xn, ' TODO : Add test name');
        # TEST
        ok($xn->isSameNode($cn[3]), ' TODO : Add test name');
        @cn2 = $node->childNodes;
        # TEST
        is(scalar(@cn2), 6, ' TODO : Add test name');

        $frag->appendChild( $node1 );
        $frag->appendChild( $node2 );

        $xn = $node->insertBefore( $frag, $cn[0] );
        # TEST
        ok($xn, ' TODO : Add test name');
        # TEST
        ok($node1->isSameNode($node->firstChild), ' TODO : Add test name');
        @cn2 = $node->childNodes;
        # TEST
        is(scalar(@cn2), 6, ' TODO : Add test name');
    }

    # 2.2 Invalid Operations


    # 2.3 DOM extensions
    {
        my $str = "<foo><bar/>com</foo>";
        my $doc = XML::LibXML->new->parse_string( $str );
        my $elem= $doc->documentElement;
        # TEST
        ok( $elem, ' TODO : Add test name' );
        # TEST
        ok( $elem->hasChildNodes, ' TODO : Add test name' );
        $elem->removeChildNodes;
        # TEST
        is( $elem->hasChildNodes,0, ' TODO : Add test name' );
        $elem->toString;
    }
}

# 3   Standalone With NameSpaces

{
    my $doc = XML::LibXML::Document->new();
    my $URI ="http://kungfoo";
    my $pre = "foo";
    my $name= "bar";

    my $elem = $doc->createElementNS($URI, $pre.":".$name);

    # TEST

    ok($elem, ' TODO : Add test name');
    # TEST
    is($elem->nodeName, $pre.":".$name, ' TODO : Add test name');
    # TEST
    is($elem->namespaceURI, $URI, ' TODO : Add test name');
    # TEST
    is($elem->prefix, $pre, ' TODO : Add test name');
    # TEST
    is($elem->localname, $name, ' TODO : Add test name' );

    # TEST

    is( $elem->lookupNamespacePrefix( $URI ), $pre, ' TODO : Add test name');
    # TEST
    is( $elem->lookupNamespaceURI( $pre ), $URI, ' TODO : Add test name');

    my @ns = $elem->getNamespaces;
    # TEST
    is( scalar(@ns) ,1, ' TODO : Add test name' );
}

# 4.   Document swtiching

{
    # 4.1 simple document
    my $docA = XML::LibXML::Document->new;
    {
        my $docB = XML::LibXML::Document->new;
        my $e1   = $docB->createElement( "A" );
        my $e2   = $docB->createElement( "B" );
        my $e3   = $docB->createElementNS( "http://kungfoo", "C:D" );
        $e1->appendChild( $e2 );
        $e1->appendChild( $e3 );

        $docA->setDocumentElement( $e1 );
    }
    my $elem = $docA->documentElement;
    my @c = $elem->childNodes;
    my $xroot = $c[0]->ownerDocument;
    # TEST
    ok( $xroot->isSameNode($docA), ' TODO : Add test name' );


}

# 5.   libxml2 specials

{
    my $docA = XML::LibXML::Document->new;
    my $e1   = $docA->createElement( "A" );
    my $e2   = $docA->createElement( "B" );
    my $e3   = $docA->createElement( "C" );

    $e1->appendChild( $e2 );
    my $x = $e2->replaceNode( $e3 );
    my @cn = $e1->childNodes;
    # TEST
    ok(@cn, ' TODO : Add test name');
    # TEST
    is( scalar(@cn), 1, ' TODO : Add test name' );
    # TEST
    ok($cn[0]->isSameNode($e3), ' TODO : Add test name');
    # TEST
    ok($x->isSameNode($e2), ' TODO : Add test name');

    $e3->addSibling( $e2 );
    @cn = $e1->childNodes;
    # TEST
    is( scalar(@cn), 2, ' TODO : Add test name' );
    # TEST
    ok($cn[0]->isSameNode($e3), ' TODO : Add test name');
    # TEST
    ok($cn[1]->isSameNode($e2), ' TODO : Add test name');
}

# 5b.  replaceNode with standalone new node (GH #62)
#      When $new was created via Element->new (no document), and the old
#      node's parent proxy had no other Perl references, replaceNode would
#      use-after-free the parent proxy.
{
    my $dom;
    my $foo;
    my $setup = sub {
        $dom = XML::LibXML::Document->new;
        my $root = $dom->createElement('root');
        $dom->setDocumentElement($root);
        $foo = XML::LibXML::Element->new('foo');
        $root->appendChild($foo);
    };
    $setup->();

    my $bar = XML::LibXML::Element->new('bar');
    $foo->replaceNode($bar);
    undef $bar;
    undef $foo;
    undef $dom;
    # TEST
    pass('replaceNode with standalone node does not double-free (GH #62)');

    $setup->();
    my $baz = XML::LibXML::Element->new('baz');
    $foo->replaceNode($baz);
    # TEST
    is($dom->documentElement->toString, '<root><baz/></root>',
        'replaceNode correctly inserts standalone node');
}

# 6.   implicit attribute manipulation

{
    my $parser = XML::LibXML->new();
    my $doc = $parser->parse_string( '<foo bar="foo"/>' );
    my $root = $doc->documentElement;
    my $attributes = $root->attributes;
    # TEST
    ok($attributes, ' TODO : Add test name');

    my $newAttr = $doc->createAttribute( "kung", "foo" );
    $attributes->setNamedItem( $newAttr );

    my @att = $root->attributes;
    # TEST
    ok(@att, ' TODO : Add test name');
    # TEST
    is(scalar(@att), 2, ' TODO : Add test name');
    $newAttr = $doc->createAttributeNS( "http://kungfoo", "x:kung", "foo" );

    $attributes->setNamedItem($newAttr);
    @att = $root->attributes;
    # TEST
    ok(@att, ' TODO : Add test name');
    # TEST
    is(scalar(@att), 4, ' TODO : Add test name'); # because of the namespace ...

    $newAttr = $doc->createAttributeNS( "http://kungfoo", "x:kung", "bar" );
    $attributes->setNamedItem($newAttr);
    @att = $root->attributes;
    # TEST
    ok(@att, ' TODO : Add test name');
    # TEST
    is(scalar(@att), 4, ' TODO : Add test name');
    # TEST
    ok($att[2]->isSameNode($newAttr), ' TODO : Add test name');

    $attributes->removeNamedItem("x:kung");

    @att = $root->attributes;
    # TEST
    ok(@att, ' TODO : Add test name');
    # TEST
    is(scalar(@att), 3, ' TODO : Add test name');
    # TEST
    is($attributes->length, 3, ' TODO : Add test name');
}

# 7. importing and adopting

{
    my $parser = XML::LibXML->new;
    my $doc1 = $parser->parse_string( "<foo>bar<foobar/></foo>" );
    my $doc2 = XML::LibXML::Document->new;

    # TEST

    ok( $doc1 && $doc2, ' TODO : Add test name' );
    my $rnode1 = $doc1->documentElement;
    # TEST
    ok( $rnode1, ' TODO : Add test name' );
    my $rnode2 = $doc2->importNode( $rnode1 );
    # TEST
    ok( ! $rnode2->isSameNode( $rnode1 ), ' TODO : Add test name' ) ;
    $doc2->setDocumentElement( $rnode2 );

    my $node = $rnode2->cloneNode(0);
    # TEST
    ok( $node, ' TODO : Add test name' );
    my $cndoc = $node->ownerDocument;
    # TEST
    ok( $cndoc, ' TODO : Add test name' );
    # TEST
    ok( $cndoc->isSameNode( $doc2 ), ' TODO : Add test name' );

    my $xnode = XML::LibXML::Element->new("test");

    my $node2 = $doc2->importNode($xnode);
    # TEST
    ok( $node2, ' TODO : Add test name' );
    my $cndoc2 = $node2->ownerDocument;
    # TEST
    ok( $cndoc2, ' TODO : Add test name' );
    # TEST
    ok( $cndoc2->isSameNode( $doc2 ), ' TODO : Add test name' );

    my $doc3 = XML::LibXML::Document->new;
    my $node3 = $doc3->adoptNode( $xnode );
    # TEST
    ok( $node3, ' TODO : Add test name' );
    # TEST
    ok( $xnode->isSameNode( $node3 ), ' TODO : Add test name' );
    # TEST
    ok( $doc3->isSameNode( $node3->ownerDocument ), ' TODO : Add test name' );

    my $xnode2 = XML::LibXML::Element->new("test");
    $xnode2->setOwnerDocument( $doc3 ); # alternate version of adopt node
    # TEST
    ok( $xnode2->ownerDocument, ' TODO : Add test name' );
    # TEST
    ok( $doc3->isSameNode( $xnode2->ownerDocument ), ' TODO : Add test name' );
}

{
  # appending empty fragment
  my $doc = XML::LibXML::Document->new();
  my $frag = $doc->createDocumentFragment();
  my $root = $doc->createElement( 'foo' );
  my $r = $root->appendChild( $frag );
  # TEST
  ok( $r, ' TODO : Add test name' );
}

{
   my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
   my $schema = $doc->createElement('sphinx:schema');
   eval { $schema->appendChild( $schema ) };
   # TEST
   like ($@, qr/HIERARCHY_REQUEST_ERR/,
       ' Thrown HIERARCHY_REQUEST_ERR exception'
   );
}

{
   my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
   my $attr = $doc->createAttribute('test','bar');
   my $ent = $doc->createEntityReference('foo');
   my $text = $doc->createTextNode('baz');
   $attr->appendChild($ent);
   $attr->appendChild($text);
   # TEST
   ok($attr->toString() eq ' test="bar&foo;baz"', ' TODO : Add test name');
}

{
    my $string = <<'EOF';
<r>
  <a/>
	  <b/>
  <![CDATA[

  ]]>
  <!-- foo -->
  <![CDATA[
    x
  ]]>
  <?foo bar?>
  <c/>
  text
</r>
EOF

    # TEST:$count=2;
    foreach my $arg_to_parse ($string, \$string)
    {
        my $doc = XML::LibXML->load_xml(string=>$arg_to_parse);
        my $r = $doc->getDocumentElement;
        # TEST*$count
        ok($r, ' TODO : Add test name');
        my @nonblank = $r->nonBlankChildNodes;
        # TEST*$count
        is(join(',',map $_->nodeName,@nonblank), 'a,b,#comment,#cdata-section,foo,c,#text', ' TODO : Add test name' );
        # TEST*$count
        is($r->firstChild->nodeName, '#text', ' TODO : Add test name');

        my @all = $r->childNodes;
        # TEST*$count
        is(join(',',map $_->nodeName,@all), '#text,a,#text,b,#text,#cdata-section,#text,#comment,#text,#cdata-section,#text,foo,#text,c,#text', ' TODO : Add test name' );

        my $f = $r->firstNonBlankChild;
        my $p;
        # TEST*$count
        is($f->nodeName, 'a', ' TODO : Add test name');
        # TEST*$count
        is($f->nextSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        is($f->previousSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        ok( !$f->previousNonBlankSibling, ' TODO : Add test name' );

        $p = $f;
        $f=$f->nextNonBlankSibling;
        # TEST*$count
        is($f->nodeName, 'b', ' TODO : Add test name');
        # TEST*$count
        is($f->nextSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        ok( $f->previousNonBlankSibling->isSameNode($p), ' TODO : Add test name' );

        $p = $f;
        $f=$f->nextNonBlankSibling;
        # TEST*$count
        ok($f->isa('XML::LibXML::Comment'), ' TODO : Add test name');
        # TEST*$count
        is($f->nextSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        ok( $f->previousNonBlankSibling->isSameNode($p), ' TODO : Add test name' );

        $p = $f;
        $f=$f->nextNonBlankSibling;
        # TEST*$count
        ok($f->isa('XML::LibXML::CDATASection'), ' TODO : Add test name');
        # TEST*$count
        is($f->nextSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        ok( $f->previousNonBlankSibling->isSameNode($p), ' TODO : Add test name' );

        $p = $f;
        $f=$f->nextNonBlankSibling;
        # TEST*$count
        ok($f->isa('XML::LibXML::PI'), ' TODO : Add test name');
        # TEST*$count
        is($f->nextSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        ok( $f->previousNonBlankSibling->isSameNode($p), ' TODO : Add test name' );

        $p = $f;
        $f=$f->nextNonBlankSibling;
        # TEST*$count
        is($f->nodeName, 'c', ' TODO : Add test name');
        # TEST*$count
        is($f->nextSibling->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        ok( $f->previousNonBlankSibling->isSameNode($p), ' TODO : Add test name' );

        $p = $f;
        $f=$f->nextNonBlankSibling;
        # TEST*$count
        is($f->nodeName, '#text', ' TODO : Add test name');
        # TEST*$count
        is($f->nodeValue, "\n  text\n", ' TODO : Add test name');
        # TEST*$count
        ok(!$f->nextSibling, ' TODO : Add test name');
        # TEST*$count
        ok( $f->previousNonBlankSibling->isSameNode($p), ' TODO : Add test name' );

        $f=$f->nextNonBlankSibling;
        # TEST*$count
        ok(!defined $f, ' TODO : Add test name');

    }
}

{
    # RT #94149
    # https://rt.cpan.org/Public/Bug/Display.html?id=94149

    my $orig = XML::LibXML::Text->new('Double ');
    my $free = XML::LibXML::Text->new('Free');
    my $ret = $orig->addSibling($free);
    # TEST
    is( $ret->textContent, 'Double Free', 'merge text nodes with addSibling' );
    # TEST
    ok( !eval { $free->nodeName; 1 }, 'merge text nodes with addSibling: merged-away handle is invalidated' );
}

{
    # GH #160 / RT #157828
    # attributes() and hasAttributes() must not crash on entity declaration
    # nodes (XML_ENTITY_DECL, type 17). Entity decl nodes use a different
    # struct layout (xmlEntity) where the 'properties' offset contains
    # unrelated fields. Accessing self->properties on such nodes reads
    # garbage and segfaults.
    my $doc = XML::LibXML->new->parse_string(
        '<?xml version="1.0"?><!DOCTYPE doc [ <!ENTITY nbsp "&#xa0;"> ]><doc/>');
    my $dtd = ($doc->childNodes())[0];
    my ($entity) = $dtd->childNodes();

    # TEST
    is($entity->nodeType, XML_ENTITY_DECL, 'entity decl node type');
    # TEST
    is($entity->nodeName, 'nbsp', 'entity decl node name');
    # TEST
    is($entity->hasAttributes, 0, 'entity decl hasAttributes returns 0');

    my @attrs = $entity->attributes();
    # TEST
    is(scalar @attrs, 0, 'entity decl attributes() returns empty list');

    my $map = $entity->attributes();
    # TEST
    is($map->length, 0, 'entity decl attributes() returns empty NamedNodeMap in scalar context');

    # TEST
    is($doc->hasAttributes, 0, 'document node hasAttributes returns 0');
}


{
    # addSibling with an attribute replaces an existing attribute of the
    # same name. libxml2 frees the replaced attribute, which used to leave
    # any Perl handle to it pointing at freed memory. The replaced
    # attribute must instead survive as a detached node.

    my $parser = XML::LibXML->new;

    # Another attribute is replaced.
    my $doc = $parser->parse_string('<r a="1" b="2"/>');
    my $elem = $doc->documentElement;
    my $old = $elem->getAttributeNode('a');
    my $ret = $elem->getAttributeNode('b')->addSibling($doc->createAttribute('a', '3'));
    # TEST
    is( $elem->getAttribute('a'), '3', 'addSibling attr: replacement value set' );
    # TEST
    is( $ret->value, '3', 'addSibling attr: returns the new attribute' );
    # TEST
    is( eval { $old->value }, '1', 'addSibling attr: replaced attribute handle still valid' );
    # TEST
    ok( !defined $old->parentNode, 'addSibling attr: replaced attribute is detached' );

    # self is the attribute being replaced, and it is the only one.
    $doc = $parser->parse_string('<r a="1"/>');
    $elem = $doc->documentElement;
    $old = $elem->getAttributeNode('a');
    $old->addSibling($doc->createAttribute('a', '2'));
    # TEST
    is( $elem->toString, '<r a="2"/>', 'addSibling attr on self: replacement in tree' );
    # TEST
    is( eval { $old->value }, '1', 'addSibling attr on self: old handle still valid' );
    undef $doc;
    undef $elem;
    # TEST
    is( eval { $old->nodeName }, 'a', 'addSibling attr on self: old handle outlives document' );

    # Namespaced attribute is replaced.
    $doc = $parser->parse_string('<r xmlns:p="urn:x" p:a="1" b="2"/>');
    $elem = $doc->documentElement;
    $old = $elem->getAttributeNodeNS('urn:x', 'a');
    $elem->getAttributeNode('b')->addSibling($doc->createAttributeNS('urn:x', 'p:a', '2'));
    # TEST
    is( eval { $old->value }, '1', 'addSibling namespaced attr: replaced attribute handle still valid' );
}

{
    # The new attribute may still be attached to another element. It must be
    # moved, not linked into two attribute lists at once. This covers both
    # the path where self is the only attribute (xmlAddChild, which doesn't
    # unlink before libxml2 2.13) and the path via a neighbouring attribute.

    for my $case ( [ 'only attribute', '<r a="1"/>' ], [ 'with neighbour', '<r a="1" z="2"/>' ] ) {
        my ( $label, $r_xml ) = @$case;
        my $doc = XML::LibXML->new->parse_string("<top>$r_xml<s b=\"0\" a=\"X\" c=\"Y\"/></top>");
        my ( $r, $s ) = $doc->documentElement->childNodes;
        my $old = $r->getAttributeNode('a');
        $old->addSibling( $s->getAttributeNode('a') );
        # TEST*2
        is( $r->getAttribute('a'), 'X', "addSibling attached attr ($label): moved to target" );
        # TEST*2
        is( join( ',', map { $_->nodeName } $s->attributes ), 'b,c',
            "addSibling attached attr ($label): removed from source element" );
    }
}
{
    # GH #246
    # addSibling double-free when text merging happens via parent's last child.
    # xmlAddSibling navigates to parent->last before merging; the old code only
    # checked self->type, missing merges triggered by the last sibling.

    my $div = XML::LibXML::Element->new("div");
    $div->addChild(XML::LibXML::Element->new("font"));
    my $font = XML::LibXML::Element->new("font");
    $div->addChild($font);
    my $text1 = XML::LibXML::Text->new("Ok");
    my $text2 = XML::LibXML::Text->new("not ok");
    $font->addSibling($text1);
    $font->addSibling($text2);

    my @cn = $div->childNodes;
    # TEST
    is( scalar(@cn), 3, 'addSibling text merge via last sibling: child count' );
    # TEST
    is( $cn[2]->nodeType, XML_TEXT_NODE, 'addSibling text merge via last sibling: node type' );
    # TEST
    is( $cn[2]->textContent, 'Oknot ok', 'addSibling text merge via last sibling: merged content' );
    # TEST
    ok( !eval { $text2->nodeName; 1 }, 'addSibling text merge via last sibling: merged-away handle is invalidated' );
}


{
    # GH #246: a text node merged away by addSibling may come from another
    # document or from elsewhere in the same tree. Its handle must be
    # invalidated, and dropping it must release its old owner cleanly.

    my $parser = XML::LibXML->new;

    # From another document.
    my $doc  = $parser->parse_string('<r><e/>t1</r>');
    my $doc2 = $parser->parse_string('<q>other</q>');
    my $text = $doc2->documentElement->firstChild;
    my ($e)  = $doc->findnodes('//e');
    my $ret  = $e->addSibling($text);
    # TEST
    is( $ret->textContent, 't1other', 'addSibling merge from other doc: merged content' );
    # TEST
    ok( !eval { $text->nodeName; 1 }, 'addSibling merge from other doc: merged-away handle is invalidated' );
    # TEST
    is( $doc2->documentElement->toString, '<q/>', 'addSibling merge from other doc: source document no longer has the node' );
    undef $text;
    undef $doc2;
    # TEST
    is( $doc->documentElement->toString, '<r><e/>t1other</r>', 'addSibling merge from other doc: target intact after source freed' );

    # From elsewhere in the same tree.
    $doc  = $parser->parse_string('<r><e>in</e>tail</r>');
    ($e)  = $doc->findnodes('//e');
    $text = $e->firstChild;
    $ret  = $e->addSibling($text);
    # TEST
    is( $doc->documentElement->toString, '<r><e/>tailin</r>', 'addSibling merge from same tree: tree updated' );
    # TEST
    ok( !eval { $text->nodeName; 1 }, 'addSibling merge from same tree: merged-away handle is invalidated' );
    undef $text;
    # TEST
    is( $ret->textContent, 'tailin', 'addSibling merge from same tree: returned node usable after handle dropped' );
}

{
    # addSibling returns undef when libxml2 rejects the insertion.
    my $elem = XML::LibXML::Element->new('e');
    my $ret  = $elem->addSibling($elem);
    # TEST
    ok( !defined $ret, 'addSibling with itself returns undef' );
}

{
    # GH #301: addSibling with a node that is already the last sibling.
    # Before 2.13, xmlAddSibling links such a node after itself: element
    # trees get corrupted, text nodes are merged into themselves and freed.

    # Element case: node stays in place, tree not corrupted.
    my $doc = XML::LibXML->new->parse_string('<r><a/><b/></r>');
    my $r   = $doc->documentElement;
    my $a   = $r->firstChild;
    my $b   = ($r->childNodes)[1];
    my $ret = $a->addSibling($b);
    # TEST
    is( $ret->nodeName, 'b', 'addSibling last sibling element: returns the node' );
    my @cn = $r->childNodes;
    # TEST
    is( scalar(@cn), 2, 'addSibling last sibling element: child count unchanged' );
    # TEST
    ok( !defined $b->nextSibling, 'addSibling last sibling element: no self-loop in nextSibling' );
    my $a_next = $a->nextSibling;
    # TEST
    ok( defined $a_next && $a_next->isSameNode($b),
        'addSibling last sibling element: previous sibling still links to it' );

    # Text case: segfaulted before 2.13 without the fix.
    $doc = XML::LibXML->new->parse_string('<r><a/>tail</r>');
    $r   = $doc->documentElement;
    $a   = $r->firstChild;
    my $text = $r->lastChild;
    $ret = $a->addSibling($text);
    # TEST
    is( $ret->textContent, 'tail', 'addSibling last sibling text: content preserved' );
    @cn = $r->childNodes;
    # TEST
    is( scalar(@cn), 2, 'addSibling last sibling text: child count unchanged' );

    # Attribute case: before 2.13 the last attribute was dropped from its
    # element.
    $doc = XML::LibXML->new->parse_string('<r x="1" y="2"/>');
    $r   = $doc->documentElement;
    my ($x, $y) = $r->attributes;
    $ret = $x->addSibling($y);
    # TEST
    is( $ret->nodeName, 'y', 'addSibling last attribute: returns the node' );
    # TEST
    is( $r->getAttribute('y'), '2', 'addSibling last attribute: still on the element' );
    my @attrs = $r->attributes;
    # TEST
    is( scalar(@attrs), 2, 'addSibling last attribute: attribute count unchanged' );
}

{
    # Namespace declaration functions must not touch nsDef on non-element
    # nodes.  nsDef only exists in the xmlNode struct layout; on an entity
    # declaration (xmlEntity) the same offset holds unrelated data.
    my $doc = XML::LibXML->new->parse_string(
        '<?xml version="1.0"?><!DOCTYPE doc [ <!ENTITY nbsp "&#xa0;"> ]>'
        . '<doc xmlns:foo="http://example.com"/>');
    my $dtd = ($doc->childNodes())[0];
    my ($entity) = $dtd->childNodes();

    # Call Element XS methods on a non-element node via direct package
    # dispatch to exercise the type guards.
    # TEST
    is(XML::LibXML::Element::setNamespaceDeclURI($entity, undef, 'http://new'), 0,
       'setNamespaceDeclURI returns 0 on entity decl node');
    # TEST
    is(XML::LibXML::Element::setNamespaceDeclPrefix($entity, undef, 'bar'), 0,
       'setNamespaceDeclPrefix returns 0 on entity decl node');
    # TEST
    ok(!defined XML::LibXML::Element::_getNamespaceDeclURI($entity, 'foo'),
       '_getNamespaceDeclURI returns undef on entity decl node');
}

{
    # _domReconcileNs is reached with attribute nodes when an attribute is
    # imported from another document.  xmlAttr has no nsDef field (that
    # offset holds attr->id), so calling domRemoveNsDef/domAddNsDef on it
    # corrupted memory: adopting a namespaced attribute segfaulted or hung.
    my $src = XML::LibXML->load_xml(
        string => '<r xmlns:p="urn:p" p:a="1"/>');
    my $dst = XML::LibXML->load_xml(string => '<x/>');
    my $attr = $src->documentElement->getAttributeNodeNS('urn:p', 'a');
    my $adopted = $dst->adoptNode($attr);

    # TEST
    is($adopted->namespaceURI, 'urn:p',
       'adoptNode of namespaced attribute keeps its namespace URI');
    # TEST
    is($adopted->nodeName, 'p:a',
       'adoptNode of namespaced attribute keeps its prefixed name');

    my $id_src = XML::LibXML->load_xml(string => '<r xml:id="i1"/>');
    my $id = $dst->adoptNode($id_src->documentElement->getAttributeNodeNS(
        'http://www.w3.org/XML/1998/namespace', 'id'));
    # TEST
    is($id->namespaceURI, 'http://www.w3.org/XML/1998/namespace',
       'adoptNode of xml:id attribute keeps the XML namespace');
}

{
    # Moving an attribute to another document left it in its old element's
    # attribute list, so freeing the source document freed it too, and the
    # next attribute on that element was lost.
    my $src = XML::LibXML->load_xml(string => '<r a="1" b="2"/>');
    my $dst = XML::LibXML->load_xml(string => '<x/>');
    my $r = $src->documentElement;

    my $a = $dst->adoptNode($r->getAttributeNode('a'));
    # TEST
    ok(!$r->hasAttribute('a'), 'adopted attribute is removed from source');
    # TEST
    is($r->getAttribute('b'), '2', 'sibling attribute stays on source');

    $dst->documentElement->setAttributeNode($a);
    undef $r;
    undef $src;
    # TEST
    is($dst->documentElement->toString, '<x a="1"/>',
       'adopted attribute survives freeing the source document');

    my $ns_src = XML::LibXML->load_xml(string => '<r xmlns:p="urn:p" p:c="3"/>');
    my $c = $dst->adoptNode($ns_src->documentElement->getAttributeNodeNS('urn:p', 'c'));
    undef $ns_src;
    # TEST
    is($c->namespaceURI, 'urn:p',
       'adopted namespaced attribute keeps its namespace after source is freed');
    $dst->documentElement->setAttributeNodeNS($c);
    # TEST
    is($dst->documentElement->toString, '<x xmlns:p="urn:p" a="1" p:c="3"/>',
       'adopted namespaced attribute serializes with its declaration');
}

{
    # Adopting an attribute within its own document goes through
    # domUnlinkNode and _domReconcileNs.  domUnlinkNode only unhooked nodes
    # from parent->children, but attributes live on parent->properties, so
    # the attribute stayed on its element and the ones after it were lost.
    # _domReconcileNs used nsDef, which xmlAttr does not have.
    my $doc = XML::LibXML->load_xml(
        string => '<r xmlns:p="urn:p" p:a="1" b="2"/>');
    my $r = $doc->documentElement;
    my $a = $doc->adoptNode($r->getAttributeNodeNS('urn:p', 'a'));
    # TEST
    is($a->namespaceURI, 'urn:p',
       'same-document adoptNode keeps the attribute namespace');
    # TEST
    ok(!$r->hasAttributeNS('urn:p', 'a'), 'same-document adoptNode removes the attribute');
    # TEST
    is($r->getAttribute('b'), '2', 'same-document adoptNode keeps the sibling attribute');
}

# GH #304 — child of a document-owned fragment must outlive the fragment
{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $child;
    {
        my $frag = $doc->createDocumentFragment;
        $frag->appendChild($doc->createElement('a'));
        $child = $frag->firstChild;
    }
    # TEST
    is($child->nodeName, 'a',
       'GH #304: firstChild of document-owned fragment survives fragment scope');
}

{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $child;
    {
        my $frag = $doc->createDocumentFragment;
        $frag->appendChild($doc->createElement('b'));
        $child = $frag->lastChild;
    }
    # TEST
    is($child->nodeName, 'b',
       'GH #304: lastChild of document-owned fragment survives fragment scope');
}

{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my @children;
    {
        my $frag = $doc->createDocumentFragment;
        $frag->appendChild($doc->createElement('c'));
        $frag->appendChild($doc->createElement('d'));
        @children = $frag->childNodes;
    }
    # TEST
    is(scalar @children, 2,
       'GH #304: childNodes of document-owned fragment survive fragment scope');
}

{
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $deep;
    {
        my $frag = $doc->createDocumentFragment;
        my $outer = $doc->createElement('outer');
        $outer->appendChild($doc->createElement('inner'));
        $frag->appendChild($outer);
        $deep = $frag->firstChild->firstChild;
    }
    # TEST
    is($deep->nodeName, 'inner',
       'GH #304: deeply nested child of document-owned fragment survives');
}

{
    # GH #304: a nested node reached without materialising its ancestors
    # (e.g. via findnodes) must also keep the fragment alive.
    my $doc = XML::LibXML::Document->new('1.0', 'UTF-8');
    my $deep;
    {
        my $frag = $doc->createDocumentFragment;
        my $outer = $doc->createElement('outer');
        $outer->appendChild($doc->createElement('inner'));
        $frag->appendChild($outer);
        undef $outer;
        ($deep) = $frag->findnodes('.//inner');
    }
    # TEST
    is($deep->parentNode->nodeName, 'outer',
       'GH #304: findnodes result inside document-owned fragment survives');
}
