use strict;
use warnings;

use Test::More tests => 6;

use XML::LibXML;

use constant XML_PARSE_NONET => 2048;

# GH #293 — _html_options inverts no_network when falling back to the
# parser object's default.  When no_network is set on the object but NOT
# passed in $opts, _html_options should still set the XML_PARSE_NONET bit.

# 1. Parser with no_network(1), no explicit opt → flag MUST be set
{
    my $p = XML::LibXML->new;
    $p->no_network(1);
    my (undef, undef, $flags) = $p->_html_options(undef);
    # TEST
    ok($flags & XML_PARSE_NONET,
       'no_network(1) on parser → XML_PARSE_NONET set in _html_options');
}

# 2. Parser with no_network(0), no explicit opt → flag must NOT be set
{
    my $p = XML::LibXML->new;
    $p->no_network(0);
    my (undef, undef, $flags) = $p->_html_options(undef);
    # TEST
    ok(!($flags & XML_PARSE_NONET),
       'no_network(0) on parser → XML_PARSE_NONET not set');
}

# 3. Explicit no_network => 1 in opts overrides parser default (off)
{
    my $p = XML::LibXML->new;
    $p->no_network(0);
    my (undef, undef, $flags) = $p->_html_options({ no_network => 1 });
    # TEST
    ok($flags & XML_PARSE_NONET,
       'explicit no_network => 1 in opts → flag set regardless of parser');
}

# 4. Explicit no_network => 0 in opts overrides parser default (on)
{
    my $p = XML::LibXML->new;
    $p->no_network(1);
    my (undef, undef, $flags) = $p->_html_options({ no_network => 0 });
    # TEST
    ok(!($flags & XML_PARSE_NONET),
       'explicit no_network => 0 in opts → flag cleared regardless of parser');
}

# 5. Constructor with no_network => 1, then parse_html_string opts=undef
{
    my $p = XML::LibXML->new(no_network => 1);
    my (undef, undef, $flags) = $p->_html_options(undef);
    # TEST
    ok($flags & XML_PARSE_NONET,
       'new(no_network => 1) → _html_options(undef) sets flag');
}

# 6. Default parser (no_network not set) → flag should NOT be set
{
    my $p = XML::LibXML->new;
    my (undef, undef, $flags) = $p->_html_options(undef);
    # TEST
    ok(!($flags & XML_PARSE_NONET),
       'default parser → XML_PARSE_NONET not set');
}
