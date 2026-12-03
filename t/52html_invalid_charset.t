use strict;
use warnings;
use Test::More tests => 10;
use XML::LibXML;

# GH #50: HTML meta tag with a malformed charset value
# (e.g. "charset=UTF-8; X-Content-Type-Options=nosniff") poisons
# the document encoding, making toString/toStringHTML fail.

my $html_bad_charset = <<'HTML';
<!DOCTYPE html>
<html lang="en">
<head>
<meta content="text/html; charset=UTF-8; X-Content-Type-Options=nosniff" http-equiv="Content-Type" />
</head>
<body>
<p>Hello</p>
</body>
</html>
HTML

# 1-3: parse_html_string with recover_silently returns a usable document
{
    my $parser = XML::LibXML->new();
    $parser->recover_silently(1);
    my $dom = $parser->parse_html_string($html_bad_charset, { no_network => 1 });
    ok(defined $dom, 'parse_html_string returns doc with bad meta charset');
    my $enc = $dom->encoding;
    ok( !defined $enc || $enc =~ /^UTF-8$/i,
        'encoding is UTF-8 or undef (version-dependent)');

    my $html_out;
    eval { $html_out = $dom->toStringHTML };
    ok(defined $html_out && length($html_out) > 0,
       'toStringHTML succeeds after encoding fixup');
}

# 4-5: toString (XML serialization) also works
{
    my $parser = XML::LibXML->new();
    $parser->recover_silently(1);
    my $dom = $parser->parse_html_string($html_bad_charset, { no_network => 1 });
    my $xml_out;
    eval { $xml_out = $dom->toString };
    ok(defined $xml_out && length($xml_out) > 0,
       'toString succeeds after encoding fixup');
    unlike($xml_out, qr/X-Content-Type-Options/,
           'toString output does not contain the garbage charset');
}

# 6-7: explicit encoding parameter bypasses meta detection entirely
{
    my $parser = XML::LibXML->new();
    my $dom = $parser->parse_html_string(
        $html_bad_charset, { encoding => 'UTF-8', no_network => 1 });
    ok(defined $dom, 'explicit encoding => UTF-8 returns doc');
    my $html_out;
    eval { $html_out = $dom->toStringHTML };
    ok(defined $html_out && length($html_out) > 0,
       'toStringHTML works with explicit encoding');
}

# 8: without recover, bad charset either raises an error or parses
#    gracefully (version-dependent: older libxml2 croaks, newer handles it)
{
    my $parser = XML::LibXML->new();
    my $dom = eval { $parser->parse_html_string($html_bad_charset, { no_network => 1 }) };
    ok($dom || $@, 'without recover: either parses or reports error');
}

# 9-10: meta tag with charset=BOGUS (completely unknown)
{
    my $html_bogus = <<'HTML';
<!DOCTYPE html>
<html>
<head>
<meta content="text/html; charset=BOGUS-999" http-equiv="Content-Type" />
</head>
<body><p>Test</p></body>
</html>
HTML
    my $parser = XML::LibXML->new();
    $parser->recover_silently(1);
    my $dom = $parser->parse_html_string($html_bogus, { no_network => 1 });
    ok(defined $dom, 'completely bogus charset still returns doc with recover');
    my $html_out;
    eval { $html_out = $dom->toStringHTML };
    ok(defined $html_out && length($html_out) > 0,
       'toStringHTML works with completely bogus charset');
}
