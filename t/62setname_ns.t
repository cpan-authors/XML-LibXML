use strict;
use warnings;
use Test::More tests => 16;
use XML::LibXML;

# setNodeName/setName and setRawName on namespaced nodes.
# Before the fix, calling these with a name that has no colon on a
# namespaced element freed an uninitialized pointer (undefined behavior).

my $xml = '<root xmlns:foo="http://example.com"><foo:child/></root>';

{
    my $doc  = XML::LibXML->new->parse_string($xml);
    my ($el) = $doc->findnodes('//foo:child');

    # TEST
    ok($el, 'got namespaced element');
    # TEST
    is($el->localname, 'child', 'localname before rename');
    # TEST
    is($el->prefix, 'foo', 'prefix before rename');

    $el->setNodeName('newname');
    # TEST
    is($el->localname, 'newname', 'setNodeName with no colon changes localname');
    # TEST
    is($el->prefix, 'foo', 'prefix preserved after setNodeName without colon');
}

{
    my $doc  = XML::LibXML->new->parse_string($xml);
    my ($el) = $doc->findnodes('//foo:child');

    $el->setNodeName('bar:renamed');
    # TEST
    is($el->localname, 'renamed', 'setNodeName with colon sets localname');
}

{
    my $doc  = XML::LibXML->new->parse_string($xml);
    my ($el) = $doc->findnodes('//foo:child');

    $el->setRawName('newraw');
    # TEST
    is($el->localname, 'newraw', 'setRawName with no colon changes localname');
    # TEST
    is($el->prefix, 'foo', 'prefix preserved after setRawName without colon');
}

{
    my $doc  = XML::LibXML->new->parse_string($xml);
    my ($el) = $doc->findnodes('//foo:child');

    $el->setRawName('bar:rawrenamed');
    # TEST
    is($el->localname, 'rawrenamed', 'setRawName with colon sets localname');
}

# Non-namespaced elements should still work.
{
    my $doc  = XML::LibXML->new->parse_string('<root><plain/></root>');
    my ($el) = $doc->findnodes('//plain');

    $el->setNodeName('changed');
    # TEST
    is($el->nodeName, 'changed', 'setNodeName on plain element');

    $el->setRawName('rawchanged');
    # TEST
    is($el->nodeName, 'rawchanged', 'setRawName on plain element');
}

# Attribute nodes with namespaces.
{
    my $doc  = XML::LibXML->new->parse_string(
        '<root xmlns:a="http://a.example"><child a:x="1"/></root>'
    );
    my ($child) = $doc->findnodes('//child');
    my $attr    = ($child->attributes)[0];

    # TEST
    ok($attr, 'got namespaced attribute');
    # TEST
    is($attr->localname, 'x', 'attr localname before rename');

    $attr->setNodeName('y');
    # TEST
    is($attr->localname, 'y', 'setNodeName on namespaced attr with no colon');
}

# Leak check: repeated setNodeName/setRawName on namespaced elements.
SKIP: {
    eval { require Test::LeakTrace; 1 }
        or skip 'Test::LeakTrace not installed', 2;
    skip 'Devel::Cover instrumentation creates false-positive leaks', 2
        if $INC{'Devel/Cover.pm'};

    for (1..5) {
        my $d = XML::LibXML->new->parse_string($xml);
        my ($e) = $d->findnodes('//foo:child');
        $e->setNodeName('a');
        $e->setNodeName('b:c');
        $e->setRawName('d');
        $e->setRawName('e:f');
    }

    # TEST
    Test::LeakTrace::no_leaks_ok(sub {
        my $d = XML::LibXML->new->parse_string($xml);
        my ($e) = $d->findnodes('//foo:child');
        $e->setNodeName('renamed');
    }, 'setNodeName on namespaced element does not leak');

    # TEST
    Test::LeakTrace::no_leaks_ok(sub {
        my $d = XML::LibXML->new->parse_string($xml);
        my ($e) = $d->findnodes('//foo:child');
        $e->setRawName('rawrenamed');
    }, 'setRawName on namespaced element does not leak');
}
