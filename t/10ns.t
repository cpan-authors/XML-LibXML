# -*- cperl -*-

use strict;
use warnings;

# Should be 137.
use Test::More tests => 176;

use XML::LibXML;
use XML::LibXML::Common qw(:libxml);

my $parser = XML::LibXML->new();

my $xml1 = <<EOX;
<a xmlns:b="http://whatever"
><x b:href="out.xml"
/><b:c/></a>
EOX

my $xml2 = <<EOX;
<a xmlns:b="http://whatever" xmlns:c="http://kungfoo"
><x b:href="out.xml"
/><b:c/><c:b/></a>
EOX

my $xml3 = <<EOX;
<a xmlns:b="http://whatever">
    <x b:href="out.xml"/>
    <x>
    <c:b xmlns:c="http://kungfoo">
        <c:d/>
    </c:b>
    </x>
    <x>
    <c:b xmlns:c="http://foobar">
        <c:d/>
    </c:b>
    </x>
</a>
EOX

print "# 1.   single namespace \n";

{
    my $doc1 = $parser->parse_string( $xml1 );
    my $elem = $doc1->documentElement;
    # TEST
    is($elem->lookupNamespaceURI( "b" ), "http://whatever", ' TODO : Add test name' );
    my @cn = $elem->childNodes;
    # TEST
    is($cn[0]->lookupNamespaceURI( "b" ), "http://whatever", ' TODO : Add test name' );
    # TEST
    is($cn[1]->namespaceURI, "http://whatever", ' TODO : Add test name' );
}

print "# 2.    multiple namespaces \n";

{
    my $doc2 = $parser->parse_string( $xml2 );

    my $elem = $doc2->documentElement;
    # TEST
    is($elem->lookupNamespaceURI( "b" ), "http://whatever", ' TODO : Add test name');
    # TEST
    is($elem->lookupNamespaceURI( "c" ), "http://kungfoo", ' TODO : Add test name');
    my @cn = $elem->childNodes;

    # TEST

    is($cn[0]->lookupNamespaceURI( "b" ), "http://whatever", ' TODO : Add test name' );
    # TEST
    is($cn[0]->lookupNamespaceURI( "c" ), "http://kungfoo", ' TODO : Add test name');

    # TEST

    is($cn[1]->namespaceURI, "http://whatever", ' TODO : Add test name' );
    # TEST
    is($cn[2]->namespaceURI, "http://kungfoo", ' TODO : Add test name' );
}

print "# 3.   nested names \n";

{
    my $doc3 = $parser->parse_string( $xml3 );
    my $elem = $doc3->documentElement;
    my @cn = $elem->childNodes;
    my @xs = grep { $_->nodeType == XML_ELEMENT_NODE } @cn;

    my @x1 = $xs[1]->childNodes; my @x2 = $xs[2]->childNodes;

    # TEST

    is( $x1[1]->namespaceURI , "http://kungfoo", ' TODO : Add test name' );
    # TEST
    is( $x2[1]->namespaceURI , "http://foobar", ' TODO : Add test name' );

    # namespace scopeing
    # TEST
    ok( !defined($elem->lookupNamespacePrefix( "http://kungfoo" )), ' TODO : Add test name' );
    # TEST
    ok( !defined($elem->lookupNamespacePrefix( "http://foobar" )), ' TODO : Add test name' );
}

print "# 4. post creation namespace setting\n";
{
    my $e1 = XML::LibXML::Element->new("foo");
    my $e2 = XML::LibXML::Element->new("bar:foo");
    my $e3 = XML::LibXML::Element->new("foo");
    $e3->setAttribute( "kung", "foo" );
    my $a = $e3->getAttributeNode("kung");

    $e1->appendChild($e2);
    $e2->appendChild($e3);
    # TEST
    ok( $e2->setNamespace("http://kungfoo", "bar"), ' TODO : Add test name' );
    # TEST
    ok( $a->setNamespace("http://kungfoo", "bar"), ' TODO : Add test name' );
    # TEST
    is( $a->nodeName, "bar:kung", ' TODO : Add test name' );
}

print "# 5. importing namespaces\n";

{

    my $doca = XML::LibXML->createDocument;
    my $docb = XML::LibXML->new()->parse_string( <<EOX );
<x:a xmlns:x="http://foo.bar"><x:b/></x:a>
EOX

    my $b = $docb->documentElement->firstChild;

    my $c = $doca->importNode( $b );

    my @attra = $c->attributes;
    # TEST
    is( scalar(@attra), 1, ' TODO : Add test name' );
    # TEST
    is( $attra[0]->nodeType, 18, ' TODO : Add test name' );
    my $d = $doca->adoptNode($b);

    # TEST

    ok( $d->isSameNode( $b ), ' TODO : Add test name' );
    my @attrb = $d->attributes;
    # TEST
    is( scalar(@attrb), 1, ' TODO : Add test name' );
    # TEST
    is( $attrb[0]->nodeType, 18, ' TODO : Add test name' );
}

print "# 6. lossless setting of namespaces with setAttribute\n";
# reported by Kurt George Gjerde
{
    my $doc = XML::LibXML->createDocument;
    my $root = $doc->createElementNS('http://example.com', 'document');
    $root->setAttribute('xmlns:xxx', 'http://example.com');
    $root->setAttribute('xmlns:yyy', 'http://yonder.com');
    $doc->setDocumentElement( $root );

    my $strnode = $root->toString();
    # TEST
    ok ( $strnode =~ /xmlns:xxx/ and $strnode =~ /xmlns=/, ' TODO : Add test name' );
}

print "# 7. namespaced attributes\n";
{
    my $doc = XML::LibXML->new->parse_string(<<'EOF');
<test xmlns:xxx="http://example.com"/>
EOF
    my $root = $doc->getDocumentElement();
    # namespaced attributes
    $root->setAttribute('xxx:attr', 'value');
    # TEST
    ok ( $root->getAttributeNode('xxx:attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xxx:attr'), 'value', ' TODO : Add test name' );
    print $root->toString(1),"\n";
    # TEST
    ok ( $root->getAttributeNodeNS('http://example.com','attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNS('http://example.com','attr'), 'value', ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNode('xxx:attr')->getNamespaceURI(), 'http://example.com', ' TODO : Add test name');

    #change encoding to UTF-8 and retest
    $doc->setEncoding('UTF-8');
    # namespaced attributes
    $root->setAttribute('xxx:attr', 'value');
    # TEST
    ok ( $root->getAttributeNode('xxx:attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xxx:attr'), 'value', ' TODO : Add test name' );
    print $root->toString(1),"\n";
    # TEST
    ok ( $root->getAttributeNodeNS('http://example.com','attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNS('http://example.com','attr'), 'value', ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNode('xxx:attr')->getNamespaceURI(),
        'http://example.com', ' TODO : Add test name');
}

print "# 8. changing namespace declarations\n";
{
    my $xmlns = 'http://www.w3.org/2000/xmlns/';

    my $doc = XML::LibXML->createDocument;
    my $root = $doc->createElementNS('http://example.com', 'document');
    $root->setAttributeNS($xmlns, 'xmlns:xxx', 'http://example.com');
    $root->setAttribute('xmlns:yyy', 'http://yonder.com');
    $doc->setDocumentElement( $root );

    # can we get the namespaces ?
    # TEST
    is ( $root->getAttribute('xmlns:xxx'), 'http://example.com', ' TODO : Add test name');
    # TEST
    is ( $root->getAttributeNS($xmlns,'xmlns'), 'http://example.com', ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xmlns:yyy'), 'http://yonder.com', ' TODO : Add test name');
    # TEST
    is ( $root->lookupNamespacePrefix('http://yonder.com'), 'yyy', ' TODO : Add test name');
    # TEST
    is ( $root->lookupNamespaceURI('yyy'), 'http://yonder.com', ' TODO : Add test name');

    # can we change the namespaces ?
    # TEST
    ok ( $root->setAttribute('xmlns:yyy', 'http://newyonder.com'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xmlns:yyy'), 'http://newyonder.com', ' TODO : Add test name');
    # TEST
    is ( $root->lookupNamespacePrefix('http://newyonder.com'), 'yyy', ' TODO : Add test name');
    # TEST
    is ( $root->lookupNamespaceURI('yyy'), 'http://newyonder.com', ' TODO : Add test name');

    # can we change the default namespace ?
    $root->setAttribute('xmlns', 'http://other.com' );
    # TEST
    is ( $root->getAttribute('xmlns'), 'http://other.com', ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespacePrefix('http://other.com'), "", ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI(''), 'http://other.com', ' TODO : Add test name' );

    # non-existent namespaces
    # TEST
    is ( $root->lookupNamespaceURI('foo'), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespacePrefix('foo'), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xmlns:foo'), undef, ' TODO : Add test name' );

    # changing namespace declaration URI and prefix
    # TEST
    ok ( $root->setNamespaceDeclURI('yyy', 'http://changed.com'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xmlns:yyy'), 'http://changed.com', ' TODO : Add test name');
    # TEST
    is ( $root->lookupNamespaceURI('yyy'), 'http://changed.com', ' TODO : Add test name');
    eval { $root->setNamespaceDeclPrefix('yyy','xxx'); };
    # TEST
    ok ( $@, ' TODO : Add test name' );  # prefix occupied
    eval { $root->setNamespaceDeclPrefix('yyy',''); };
    # TEST
    ok ( $@, ' TODO : Add test name' );  # prefix occupied
    # TEST
    ok ( $root->setNamespaceDeclPrefix('yyy', 'zzz'), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI('yyy'), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI('zzz'), 'http://changed.com', ' TODO : Add test name' );
    # TEST
    ok ( $root->setNamespaceDeclURI('zzz',undef ), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI('zzz'), undef, ' TODO : Add test name' );

    my $strnode = $root->toString();
    # TEST
    ok ( $strnode !~ /xmlns:zzz/, ' TODO : Add test name' );

    # changing the default namespace declaration
    # TEST
    ok ( $root->setNamespaceDeclURI('','http://test'), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI(''), 'http://test', ' TODO : Add test name' );
    # TEST
    is ( $root->getNamespaceURI(), 'http://test', ' TODO : Add test name' );

    # changing prefix of the default ns declaration
    # TEST
    ok ( $root->setNamespaceDeclPrefix('','foo'), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI(''), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI('foo'), 'http://test', ' TODO : Add test name' );
    # TEST
    is ( $root->getNamespaceURI(),  'http://test', ' TODO : Add test name' );
    # TEST
    is ( $root->prefix(),  'foo', ' TODO : Add test name' );

    # turning a ns declaration to a default ns declaration
    # TEST
    ok ( $root->setNamespaceDeclPrefix('foo',''), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI('foo'), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI(''), 'http://test', ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI(undef), 'http://test', ' TODO : Add test name' );
    # TEST
    is ( $root->getNamespaceURI(),  'http://test', ' TODO : Add test name' );
    # TEST
    is ( $root->prefix(),  undef, ' TODO : Add test name' );

    # removing the default ns declaration
    # TEST
    ok ( $root->setNamespaceDeclURI('',undef), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI(''), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->getNamespaceURI(), undef, ' TODO : Add test name' );

    $strnode = $root->toString();
    # TEST
    ok ( $strnode !~ /xmlns=/, ' TODO : Add test name' );

    # namespaced attributes
    $root->setAttribute('xxx:attr', 'value');
    # TEST
    ok ( $root->getAttributeNode('xxx:attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('xxx:attr'), 'value', ' TODO : Add test name' );
    print $root->toString(1),"\n";
    # TEST
    ok ( $root->getAttributeNodeNS('http://example.com','attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNS('http://example.com','attr'), 'value', ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNode('xxx:attr')->getNamespaceURI(), 'http://example.com', ' TODO : Add test name');

    # removing other xmlns declarations
    $root->addNewChild('http://example.com', 'xxx:foo');
    # TEST
    ok( $root->setNamespaceDeclURI('xxx',undef), ' TODO : Add test name' );
    # TEST
    is ( $root->lookupNamespaceURI('xxx'), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->getNamespaceURI(), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->firstChild->getNamespaceURI(), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->prefix(),  undef, ' TODO : Add test name' );
    # TEST
    is ( $root->firstChild->prefix(),  undef, ' TODO : Add test name' );


    print $root->toString(1),"\n";
    # check namespaced attributes
    # TEST
    is ( $root->getAttributeNode('xxx:attr'), undef, ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNodeNS('http://example.com', 'attr'), undef, ' TODO : Add test name' );
    # TEST
    ok ( $root->getAttributeNode('attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttribute('attr'), 'value', ' TODO : Add test name' );
    # TEST
    ok ( $root->getAttributeNodeNS(undef,'attr'), ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNS(undef,'attr'), 'value', ' TODO : Add test name' );
    # TEST
    is ( $root->getAttributeNode('attr')->getNamespaceURI(), undef, ' TODO : Add test name');


    $strnode = $root->toString();
    # TEST
    ok ( $strnode !~ /xmlns=/, ' TODO : Add test name' );
    # TEST
    ok ( $strnode !~ /xmlns:xxx=/, ' TODO : Add test name' );
    # TEST
    ok ( $strnode =~ /<foo/, ' TODO : Add test name' );

    # TEST

    ok ( $root->setNamespaceDeclPrefix('xxx',undef), ' TODO : Add test name' );

    # TEST

    is ( $doc->findnodes('/document/foo')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $doc->findnodes('/document[foo]')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $doc->findnodes('/document[*]')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $doc->findnodes('/document[@attr and foo]')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $doc->findvalue('/document/@attr'), 'value', ' TODO : Add test name' );

    my $xp = XML::LibXML::XPathContext->new($doc);
    # TEST
    is ( $xp->findnodes('/document/foo')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $xp->findnodes('/document[foo]')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $xp->findnodes('/document[*]')->size(), 1, ' TODO : Add test name' );

    # TEST

    is ( $xp->findnodes('/document[@attr and foo]')->size(), 1, ' TODO : Add test name' );
    # TEST
    is ( $xp->findvalue('/document/@attr'), 'value', ' TODO : Add test name' );

    # TEST

    is ( $root->firstChild->prefix(),  undef, ' TODO : Add test name' );
}

print "# 9. namespace reconciliation\n";
{
    my $doc = XML::LibXML->createDocument( 'http://default', 'root' );
    my $root = $doc->documentElement;
    $root->setNamespace( 'http://children', 'child', 0 );

    $root->appendChild( my $n = $doc->createElementNS( 'http://default', 'branch' ));
    # appending an element in the same namespace will
    # strip its declaration
    # TEST
    ok( !defined($n->getAttribute( 'xmlns' )), ' TODO : Add test name' );

    $n->appendChild( my $a = $doc->createElementNS( 'http://children', 'child:a' ));
    $n->appendChild( my $b = $doc->createElementNS( 'http://children', 'child:b' ));

    $n->appendChild( my $c = $doc->createElementNS( 'http://children', 'child:c' ));
    # appending $c strips the declaration
    # TEST
    ok( !defined($c->getAttribute('xmlns:child')), ' TODO : Add test name' );

    # add another prefix for children
    $c->setAttribute( 'xmlns:foo', 'http://children' );
    # TEST
    is( $c->getAttribute( 'xmlns:foo' ), 'http://children', ' TODO : Add test name' );

    $n->appendChild( my $d = $doc->createElementNS( 'http://other', 'branch' ));
    # appending an element with a new default namespace
    # will leave it declared
    # TEST
    is( $d->getAttribute( 'xmlns' ), 'http://other', ' TODO : Add test name' );

    my $doca = XML::LibXML->createDocument( 'http://default/', 'root' );
    $doca->adoptNode( $a );
    $doca->adoptNode( $b );
    $doca->documentElement->appendChild( $a );
    $doca->documentElement->appendChild( $b );

    # Because the child namespace isn't defined in $doca
    # it should get declared on both child nodes $a and $b
    # TEST
    is( $a->getAttribute( 'xmlns:child' ), 'http://children', ' TODO : Add test name' );
    # TEST
    is( $b->getAttribute( 'xmlns:child' ), 'http://children', ' TODO : Add test name' );

    $doca = XML::LibXML->createDocument( 'http://children', 'child:root' );
    $doca->adoptNode( $a );
    $doca->documentElement->appendChild( $a );

    # $doca declares the child namespace, so the declaration
    # should now get stripped from $a
    # TEST
    ok( !defined($a->getAttribute( 'xmlns:child' )), ' TODO : Add test name' );

    $doca->documentElement->removeChild( $a );

    # $a should now have its namespace re-declared
    # TEST
    is( $a->getAttribute( 'xmlns:child' ), 'http://children', ' TODO : Add test name' );

    $doca->documentElement->appendChild( $a );

    # $doca declares the child namespace, so the declaration
    # should now get stripped from $a
    # TEST
    ok( !defined($a->getAttribute( 'xmlns:child' )), ' TODO : Add test name' );


    $doc = XML::LibXML::Document->new;
    $n = $doc->createElement( 'didl' );
    $n->setAttribute( "xmlns:xsi"=>"http://www.w3.org/2001/XMLSchema-instance" );

    $a = $doc->createElement( 'dc' );
    $a->setAttribute( "xmlns:xsi"=>"http://www.w3.org/2001/XMLSchema-instance" );
    $a->setAttribute( "xsi:schemaLocation"=>"http://www.openarchives.org/OAI/2.0/oai_dc/ http://www.openarchives
.org/OAI/2.0/oai_dc.xsd" );

    $n->appendChild( $a );

    # the declaration for xsi should be stripped
    # TEST
    ok( !defined($a->getAttribute( 'xmlns:xsi' )), ' TODO : Add test name' );

    $n->removeChild( $a );

    # should be a new declaration for xsi in $a
    # TEST
    is( $a->getAttribute( 'xmlns:xsi' ), 'http://www.w3.org/2001/XMLSchema-instance', ' TODO : Add test name' );

    $b = $doc->createElement( 'foo' );
    $b->setAttribute( 'xsi:bar', 'bar' );
    $n->appendChild( $b );
    $n->removeChild( $b );

    # a prefix without a namespace can't be reliably compared,
    # so $b doesn't acquire a declaration from $n!
    # TEST
    ok( !defined($b->getAttribute( 'xmlns:xsi' )), ' TODO : Add test name' );

    # tests for reconciliation during setAttributeNodeNS
    my $attr = $doca->createAttributeNS(
        'http://children', 'child:attr','value'
    );
    # TEST
    ok($attr, ' TODO : Add test name');
    my $child= $doca->documentElement->firstChild;
    # TEST
    ok($child, ' TODO : Add test name');
    $child->setAttributeNodeNS($attr);
    # TEST
    ok ( !defined($child->getAttribute( 'xmlns:child' )), ' TODO : Add test name' );

    # due to libxml2 limitation, XML::LibXML declares the namespace
    # on the root element
    $attr = $doca->createAttributeNS('http://other','other:attr','value');
    # TEST
    ok($attr, ' TODO : Add test name');
    $child->setAttributeNodeNS($attr);
    #
    # TEST
    ok ( !defined($child->getAttribute( 'xmlns:other' )), ' TODO : Add test name' );
    # TEST
    ok ( defined($doca->documentElement->getAttribute( 'xmlns:other' )), ' TODO : Add test name' );
}

print "# 10. xml namespace\n";
{
    my $docOne = XML::LibXML->new->parse_string(
        '<foo><inc xml:id="test"/></foo>'
    );
    my $docTwo = XML::LibXML->new->parse_string(
        '<bar><urgh xml:id="foo"/></bar>'
    );

    my $inc = $docOne->getElementById('test');
    my $rep = $docTwo->getElementById('foo');
    $inc->parentNode->replaceChild($rep, $inc);
    # TEST
    is($inc->getAttributeNS('http://www.w3.org/XML/1998/namespace','id'),'test', ' TODO : Add test name');
    # TEST
    ok($inc->isSameNode($docOne->getElementById('test')), ' TODO : Add test name');
}

print "# 11. empty namespace\n";
{
    my $doc = XML::LibXML->load_xml(string => $xml1);
    my $node = $doc->find('/a/b:c')->[0];

    # TEST
    ok($node->setNamespace(""), 'removing ns from elemenet');
    # TEST
    is($node->prefix, undef, 'ns prefix removed from element');
    # TEST
    is($node->namespaceURI, undef, 'ns removed from element');
    # TEST
    is($node->getName, 'c', 'ns removed from element name');

    my $attr = $doc->find('/a/x/@b:href')->[0];

    # TEST
    ok($attr->setNamespace("", ""), 'removing ns from attr');
    # TEST
    is($attr->prefix, undef, 'ns prefix removed from attr');
    # TEST
    is($attr->namespaceURI, undef, 'ns removed from attr');
    # TEST
    is($attr->getName, 'href', 'ns removed from attr name');
}

print "# 12. namespace reconciliation during cross-document adoption\n";
{
    my $src = XML::LibXML->load_xml(string =>
        '<root xmlns:ns1="http://ns1.example.com"><ns1:child ns1:attr="val"/></root>');
    my $dst = XML::LibXML->createDocument('http://other.example.com', 'other:root');

    my $node = $src->documentElement->firstChild;
    $dst->adoptNode($node);
    $dst->documentElement->appendChild($node);

    # TEST
    is($node->namespaceURI, 'http://ns1.example.com',
       'namespace URI preserved after cross-document adoption');
    # TEST
    is($node->prefix, 'ns1',
       'namespace prefix preserved after cross-document adoption');
    # TEST
    is($node->getAttributeNS('http://ns1.example.com', 'attr'), 'val',
       'namespaced attribute preserved after cross-document adoption');
}

print "# 13. addSibling reconciles namespaces across documents (GH #302)\n";
{
    my $doc = XML::LibXML->load_xml(string => '<r><a/></r>');
    my $a   = $doc->documentElement->firstChild;
    my $d2  = XML::LibXML->load_xml(string => '<q xmlns:p="urn:p"><p:x/></q>');
    my $x_src = $d2->documentElement->firstChild;

    $a->addSibling($x_src);
    my $x = $doc->documentElement->lastChild;

    # TEST
    is($x->namespaceURI, 'urn:p',
       'addSibling: namespace URI preserved before source doc freed');
    # TEST
    is($x->prefix, 'p',
       'addSibling: prefix preserved before source doc freed');

    my $serial = $doc->documentElement->toString;
    # TEST
    like($serial, qr/xmlns:p="urn:p"/,
       'addSibling: xmlns declaration present in serialization');

    undef $d2;

    # TEST
    is($x->namespaceURI, 'urn:p',
       'addSibling: namespace URI survives source doc destruction');
    # TEST
    is($x->prefix, 'p',
       'addSibling: prefix survives source doc destruction');
}

print "# 14. addChild reconciles namespaces across documents (GH #302)\n";
{
    my $doc = XML::LibXML->load_xml(string => '<r/>');
    my $d2  = XML::LibXML->load_xml(string => '<q xmlns:p="urn:p"><p:x p:a="1"/></q>');
    my $x_src = $d2->documentElement->firstChild;

    $doc->documentElement->addChild($x_src);
    my $x = $doc->documentElement->firstChild;

    # TEST
    is($x->namespaceURI, 'urn:p',
       'addChild: namespace URI preserved');
    # TEST
    is($x->getAttributeNS('urn:p', 'a'), '1',
       'addChild: namespaced attribute preserved');

    my $serial = $doc->documentElement->toString;
    # TEST
    like($serial, qr/xmlns:p="urn:p"/,
       'addChild: xmlns declaration present in serialization');

    undef $d2;

    # TEST
    is($x->namespaceURI, 'urn:p',
       'addChild: namespace URI survives source doc destruction');
    # TEST
    is($x->getAttributeNS('urn:p', 'a'), '1',
       'addChild: namespaced attribute survives source doc destruction');
}

print "# 15. namespaced attribute moved across documents (GH #302)\n";
{
    my $doc = XML::LibXML->load_xml(string => '<r/>');
    my $d2  = XML::LibXML->load_xml(string => '<q xmlns:p="urn:p" p:a="1"/>');
    $doc->documentElement->addChild(
        $d2->documentElement->getAttributeNodeNS('urn:p', 'a'));
    undef $d2;

    my $root = $doc->documentElement;
    # TEST
    is($root->getAttributeNS('urn:p', 'a'), '1',
       'addChild attr: namespace survives source doc destruction');
    # TEST
    is($root->toString, '<r xmlns:p="urn:p" p:a="1"/>',
       'addChild attr: namespace declared on target element');
}
{
    my $doc = XML::LibXML->load_xml(string => '<r x="1"/>');
    my $d2  = XML::LibXML->load_xml(string => '<q xmlns:p="urn:p" p:a="1"/>');
    $doc->documentElement->getAttributeNode('x')->addSibling(
        $d2->documentElement->getAttributeNodeNS('urn:p', 'a'));
    undef $d2;

    my $root = $doc->documentElement;
    # TEST
    is($root->getAttributeNS('urn:p', 'a'), '1',
       'addSibling attr: namespace survives source doc destruction');
    # TEST
    is($root->toString, '<r xmlns:p="urn:p" x="1" p:a="1"/>',
       'addSibling attr: namespace declared on target element');
}

print "# 16. importNode preserves namespace on attributes (GH #308)\n";
{
    my $d1 = XML::LibXML->load_xml(string =>
        '<r xmlns:p="urn:p" p:a="1"/>');
    my $d2 = XML::LibXML->load_xml(string => '<x/>');

    my $attr = $d1->documentElement->getAttributeNodeNS('urn:p', 'a');
    my $imported = $d2->importNode($attr);

    # TEST
    is($imported->namespaceURI, 'urn:p',
       'importNode preserves namespaceURI on attribute');
    # TEST
    is($imported->nodeName, 'p:a',
       'importNode preserves qualified name on attribute');
    # TEST
    is($imported->value, '1',
       'importNode preserves attribute value');
}

print "# 17. importNode preserves namespace when target doc has matching ns\n";
{
    my $d1 = XML::LibXML->load_xml(string =>
        '<r xmlns:p="urn:p" p:a="1"/>');
    my $d2 = XML::LibXML->load_xml(string => '<x xmlns:p="urn:p"/>');

    my $attr = $d1->documentElement->getAttributeNodeNS('urn:p', 'a');
    my $imported = $d2->importNode($attr);

    # TEST
    is($imported->namespaceURI, 'urn:p',
       'importNode reuses existing namespace from target doc');
    # TEST
    is($imported->nodeName, 'p:a',
       'importNode preserves prefix when namespace exists in target');
}

print "# 18. importNode preserves namespace on element with namespaced attrs\n";
{
    my $src = XML::LibXML->load_xml(string =>
        '<root xmlns:ns="http://example.com/ns"><ns:child ns:val="42"/></root>');
    my $dst = XML::LibXML->load_xml(string => '<target/>');

    my $node = $src->documentElement->firstChild;
    my $copy = $dst->importNode($node);

    # TEST
    is($copy->namespaceURI, 'http://example.com/ns',
       'importNode preserves element namespace across documents');
    # TEST
    is($copy->getAttributeNS('http://example.com/ns', 'val'), '42',
       'importNode preserves namespaced attribute on imported element');
}

print "# 19. importNode does not share ns struct with source document\n";
{
    my $d1 = XML::LibXML->load_xml(string =>
        '<r xmlns:q="urn:q" q:x="v"/>');
    my $d2 = XML::LibXML->load_xml(string => '<y/>');

    my $imported = $d2->importNode(
        $d1->documentElement->getAttributeNodeNS('urn:q', 'x'));

    # TEST
    is($imported->namespaceURI, 'urn:q',
       'importNode preserves namespace on second import test');

    undef $d1;

    # TEST
    is($imported->namespaceURI, 'urn:q',
       'namespace survives after source document is freed');
}

print "# 20. repeated importNode of a namespaced attribute can be attached\n";
{
    my $d1 = XML::LibXML->load_xml(string => '<r xmlns:p="urn:p" p:a="1"/>');
    my $d2 = XML::LibXML->load_xml(string => '<x><y/><z/></x>');
    my $attr = $d1->documentElement->getAttributeNodeNS('urn:p', 'a');

    my ($y, $z) = $d2->documentElement->childNodes;
    $y->setAttributeNodeNS($d2->importNode($attr));
    $z->setAttributeNodeNS($d2->importNode($attr));
    undef $d1;

    # TEST
    is($y->getAttributeNS('urn:p', 'a'), '1',
       'first imported copy attached with its namespace');
    # TEST
    is($z->getAttributeNS('urn:p', 'a'), '1',
       'second imported copy attached with its namespace');
    # TEST
    is($d2->documentElement->toString,
       '<x><y xmlns:p="urn:p" p:a="1"/><z xmlns:p="urn:p" p:a="1"/></x>',
       'imported attributes serialize with namespace declarations');
}

print "# 21. setNamespace with empty URI creates xmlns=\"\" (GH #67)\n";
{
    my $doc = XML::LibXML->load_xml(string =>
        '<root xmlns="http://example.com"><child><grandchild/></child></root>');
    my $child = $doc->documentElement->firstChild;

    # TEST
    ok($child->setNamespace("", "", 1),
       'setNamespace("","",1) succeeds');
    # TEST
    is($child->namespaceURI, '',
       'element has empty namespace URI (xmlns="")');
    # TEST
    like($doc->documentElement->toString,
        qr/xmlns=""/,
        'xmlns="" declaration appears in serialization');

    my $doc2 = XML::LibXML->load_xml(string =>
        '<root xmlns="http://example.com"><child/></root>');
    my $child2 = $doc2->documentElement->firstChild;

    # TEST
    ok($child2->setNamespace("", "", 0),
       'setNamespace("","",0) succeeds (declare only)');
    # TEST
    like($doc2->documentElement->toString,
        qr/xmlns=""/,
        'xmlns="" declaration added with flag=0');
    # TEST
    is($child2->namespaceURI, 'http://example.com',
       'element stays in original namespace with flag=0');

    my $doc3 = XML::LibXML->load_xml(string => '<root><child/></root>');
    my $child3 = $doc3->documentElement->firstChild;

    # TEST
    ok($child3->setNamespace("", "", 0),
       'setNamespace("","",0) succeeds even without ancestor default ns');
    # TEST
    like($doc3->documentElement->toString,
        qr/xmlns=""/,
        'xmlns="" added when no ancestor default ns exists');

    my $doc4 = XML::LibXML->load_xml(string =>
        '<root xmlns="http://example.com"><child/></root>');
    my $child4 = $doc4->documentElement->firstChild;

    # TEST
    ok($child4->setNamespace("", "", 1),
       'child undeclares inherited default namespace');
    # TEST
    is($child4->namespaceURI, '',
       'child has empty namespace URI after undeclaring');
}
