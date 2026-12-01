use strict;
use warnings;

use Test::More tests => 27;

use XML::LibXML;

# GH #254 / RT #132739: _parse_xml_chunk passed a NULL document to
# xmlParseBalancedChunkMemory, which leaked the xmlNs libxml2 creates for
# the built-in "xml" prefix (xml:lang, xml:space) before libxml2 2.13.
# With those versions the chunk is now parsed into a private document and
# the nodes are detached from it (or copied, when the xml: prefix was used)
# before being returned. On 2.13+ the code path is unchanged. A leak cannot
# be asserted portably, so these tests exercise both cases, check that
# namespaces survive, and check that nodes stay valid after their fragment
# is gone.

my $XML_NS = 'http://www.w3.org/XML/1998/namespace';

my $parser = XML::LibXML->new();

{
    my $chunk = '<foo:bar xmlns:foo="http://example.com">content</foo:bar>';
    my $frag = $parser->parse_balanced_chunk($chunk);
    # TEST
    isa_ok($frag, 'XML::LibXML::DocumentFragment');

    my $child = $frag->firstChild;
    # TEST
    is($child->nodeName, 'foo:bar', 'prefixed element name preserved');
    # TEST
    is($child->namespaceURI, 'http://example.com', 'namespace URI preserved');
    # TEST
    is($child->prefix, 'foo', 'prefix preserved');
    # TEST
    is($child->textContent, 'content', 'text content preserved');
}

{
    my $chunk = '<root xmlns="http://default.ns"><child/></root>';
    my $frag = $parser->parse_balanced_chunk($chunk);
    my $root = $frag->firstChild;
    # TEST
    is($root->namespaceURI, 'http://default.ns', 'default namespace preserved');
    my $child = $root->firstChild;
    # TEST
    is($child->namespaceURI, 'http://default.ns', 'child inherits default namespace');
}

{
    my $chunk = '<a:x xmlns:a="urn:a"><b:y xmlns:b="urn:b"/></a:x>';
    my $frag = $parser->parse_balanced_chunk($chunk);
    my $root = $frag->firstChild;
    # TEST
    is($root->namespaceURI, 'urn:a', 'first namespace correct');
    my $child = $root->firstChild;
    # TEST
    is($child->namespaceURI, 'urn:b', 'nested namespace correct');
}

{
    my $chunk = '<item/><item/><item/>';
    my $frag = $parser->parse_balanced_chunk($chunk);
    my @children = $frag->childNodes;
    # TEST
    is(scalar @children, 3, 'multiple top-level nodes in chunk');
}

# The built-in xml: prefix is the case that leaked.
{
    my $frag = $parser->parse_balanced_chunk(
        '<x xml:lang="en"><y xml:space="preserve"/></x>');
    my $x = $frag->firstChild;
    my $lang = $x->getAttributeNodeNS($XML_NS, 'lang');
    # TEST
    ok($lang, 'xml:lang attribute found by namespace');
    # TEST
    is($lang && $lang->namespaceURI, $XML_NS, 'xml:lang has the XML namespace');
    # TEST
    is($x->firstChild->getAttributeNS($XML_NS, 'space'), 'preserve',
        'xml:space readable by namespace');
}

# Nodes moved out of the fragment must stay valid once the fragment (and
# its backing document) is gone.
{
    my $doc = XML::LibXML->load_xml(string => '<r/>');
    my $r = $doc->documentElement;
    {
        my $frag = $parser->parse_balanced_chunk('<x xml:lang="en"/>');
        $r->appendChild($frag);
    }
    $r->appendWellBalancedChunk('<w xml:lang="de"/>');

    # TEST
    is($r->firstChild->getAttributeNS($XML_NS, 'lang'), 'en',
        'xml:lang intact after appending fragment to another document');
    # TEST
    is($r->lastChild->getAttributeNS($XML_NS, 'lang'), 'de',
        'xml:lang intact after appendWellBalancedChunk');
    # TEST
    is($doc->documentElement->toString,
        '<r><x xml:lang="en"/><w xml:lang="de"/></r>',
        'serialization after moving nodes');
}

{
    my $kept;
    {
        my $frag = $parser->parse_balanced_chunk('<z xml:lang="fr"/>');
        $kept = $frag->firstChild;
        $kept->unbindNode;
    }
    # TEST
    is($kept->toString, '<z xml:lang="fr"/>',
        'unbound child outlives its fragment');
}

# Children must keep the fragment alive. An earlier version of this fix
# tied the fragment to a hidden document, so child proxies were owned by
# that document and dropping the fragment freed children still in use.
{
    my $node = $parser->parse_balanced_chunk('<a xml:lang="en"><b/></a>')
        ->firstChild;
    # TEST
    is($node->toString, '<a xml:lang="en"><b/></a>',
        'child of a temporary fragment stays valid');
}

{
    my ($kept, @found);
    {
        my $frag = $parser->parse_balanced_chunk(
            '<p xml:space="preserve"><q/></p><r/>');
        $kept  = $frag->firstChild;
        @found = $frag->findnodes('.//q | r');
    }
    # TEST
    is($kept->toString, '<p xml:space="preserve"><q/></p>',
        'child outlives its fragment');
    # TEST
    is(join(',', map { $_->nodeName } @found), 'q,r',
        'XPath results outlive their fragment');
}

{
    my $frag = $parser->parse_balanced_chunk('<x xml:lang="en"/>');
    # TEST
    ok(!defined $frag->ownerDocument, 'fragment is not tied to a document');
}

# GH #305: on libxml2 >= 2.13, xmlAddID misclassifies xml:id as a
# duplicate when the chunk is parsed without a document. The private-
# document path (originally for the xml-namespace leak, GH #254) now
# runs on all libxml2 versions, which also fixes this.
{
    my $frag = eval { $parser->parse_balanced_chunk('<a xml:id="i1"/>') };
    # TEST
    ok($frag, 'xml:id chunk parses without error');
    my $child = $frag ? $frag->firstChild : undef;
    # TEST
    is($child && $child->getAttribute('xml:id'), 'i1',
        'xml:id attribute value preserved');
}

{
    my $frag = eval {
        $parser->parse_balanced_chunk(
            '<a xml:id="x1"/><b xml:id="x2"/><c xml:id="x3"/>')
    };
    # TEST
    ok($frag, 'multiple xml:id nodes in one chunk');
    my @ids = map { $_->getAttribute('xml:id') || '' } $frag->childNodes;
    # TEST
    is(join(',', @ids), 'x1,x2,x3', 'all xml:id values preserved');
}

{
    my $frag = eval {
        $parser->parse_balanced_chunk(
            '<root xml:id="r1" xml:lang="en"><child xml:id="c1"/></root>')
    };
    # TEST
    ok($frag, 'xml:id mixed with xml:lang parses');
    my $root = $frag ? $frag->firstChild : undef;
    # TEST
    is($root && $root->firstChild && $root->firstChild->getAttribute('xml:id'),
        'c1', 'nested xml:id preserved');
}
