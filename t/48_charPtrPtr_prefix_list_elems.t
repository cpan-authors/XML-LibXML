use strict;
use warnings;

# XS_unpack_charPtrPtr() turns the inclusive-prefix arrayref passed to
# toStringEC14N() into a NULL-terminated char**.  It used to leave the
# slot for any non-SvPOK element (numbers, undef, tied scalars)
# uninitialized, handing libxml2 a garbage pointer, and it stored
# missing elements as NULL, which silently truncated the list.

use Test::More;
use XML::LibXML;

if (20617 > XML::LibXML::LIBXML_VERSION) {
    plan skip_all => 'libxml2 >= 2.6.17 required for exclusive C14N';
}

plan tests => 8;

my $doc = XML::LibXML->load_xml(string =>
    '<root xmlns:a="urn:a" xmlns:b="urn:b"/>'
);

my @warnings;
local $SIG{__WARN__} = sub { push @warnings, @_ };

sub ec14n {
    my ($list) = @_;
    @warnings = ();
    return $doc->toStringEC14N(0, undef, $list);
}

my $none = ec14n([]);
my $both = ec14n(['a', 'b']);
# TEST
isnt($both, $none, 'sanity: inclusive prefixes change the output');

# TEST
is(ec14n([undef, 'a', 'b']), $both,
    'undef before valid prefixes does not truncate the list');
# TEST
like(join('', @warnings), qr/elem 0 is undefined/,
    'undef element warns');

{
    my @sparse;
    $sparse[2] = 'b';
    $sparse[3] = 'a';
    # TEST
    is(ec14n(\@sparse), $both,
        'holes in the array do not truncate the list');
}

# TEST
is(ec14n([1, 2.5]), $none,
    'numeric elements are stringified, not left as garbage pointers');
# TEST
is_deeply(\@warnings, [], 'numeric elements do not warn');

{
    package TiedPrefix;
    sub TIESCALAR { my ($class, $v) = @_; return bless \$v, $class }
    sub FETCH     { ${$_[0]} }
}

{
    my @list = (undef, 'b');
    tie $list[0], 'TiedPrefix', 'a';
    # TEST
    is(ec14n(\@list), $both, 'tied element is fetched and used');
    # TEST
    is_deeply(\@warnings, [], 'tied element does not warn');
}
