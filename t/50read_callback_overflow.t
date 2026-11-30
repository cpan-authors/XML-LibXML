
use strict;
use warnings;

use lib './t/lib';

# Should be 5.
use Test::More tests => 5;

use XML::LibXML;

# GH #294: a read callback returning more than the $len bytes libxml2
# asked for used to overflow libxml2's buffer.  It must now be reported
# as an I/O error instead.

my $xml_content = '<root>hello</root>';

sub parse_with_reader
{
    my ($reader) = @_;

    my $icb = XML::LibXML::InputCallback->new();
    my $pos;

    $icb->register_callbacks([
        sub { return $_[0] =~ m{^myscheme:} ? 1 : 0 },
        sub { $pos = 0; return \$xml_content },
        sub { return $reader->(\$pos, @_) },
        sub { return 0 },
    ]);

    my $parser = XML::LibXML->new();
    $parser->input_callbacks($icb);

    my @warnings;
    local $SIG{__WARN__} = sub { push @warnings, @_ };

    my $doc = eval { $parser->parse_file('myscheme:test.xml') };
    return ($doc, $@, \@warnings);
}

{
    # Return the whole document padded with trailing whitespace (valid
    # XML after the root element) far beyond $len.  Before the fix the
    # excess was copied past the end of libxml2's buffer.
    my ($doc, $err, $warnings) = parse_with_reader(sub {
        my ($pos, $fh, $len) = @_;
        return '' if $$pos >= length($$fh);
        $$pos = length($$fh);
        return $$fh . (" " x ($len * 64));
    });

    # TEST
    ok(!defined $doc, 'oversized read callback result fails the parse');
    # TEST
    ok($err, '... with an error');
    # TEST
    ok((grep { /read callback returned \d+ bytes, more than the \d+ requested/ }
            @$warnings),
        '... and a warning naming the cause');
}

{
    # A callback that respects $len still works, even with a tiny chunk.
    my ($doc, $err, $warnings) = parse_with_reader(sub {
        my ($pos, $fh, $len) = @_;
        return '' if $$pos >= length($$fh);
        my $chunk = substr($$fh, $$pos, 3);
        $$pos += length($chunk);
        return $chunk;
    });

    # TEST
    is(($doc ? $doc->documentElement->textContent : undef), 'hello',
        'read callback honouring $len parses correctly');
    # TEST
    is(scalar(@$warnings), 0, '... without warnings');
}
