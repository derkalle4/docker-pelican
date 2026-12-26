#!/usr/bin/perl
# Patch XIII's IpDrvPlus.u so UdpServerQueryPlus accepts any valid UDP port as
# BindingPort. The stock 2018 InsideXIII build only allows 7000-10000 and falls
# back to 7099 outside that range. With this patch the server can always use
# game port + 1 for its query/listing port.
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);

my $original_hash = 'ce0a735cc13fbff73c82a522b98cc638df1927b3206a7ce809a4c50bd01c7146';
my $patched_hash  = '0d7268fcf9332aa881da43720d4830906580eb26a834c03eeddc0f11ef0b195c';

my $file = $ARGV[0];
die "usage: $0 <path-to-IpDrvPlus.u>\n" unless defined $file && -f $file;

open my $in, '<:raw', $file or die "open $file: $!\n";
local $/;
my $data = <$in>;
close $in or die "close $file: $!\n";

my $hash = lc sha256_hex($data);
if ($hash eq $patched_hash) {
    print "IpDrvPlus.u is already patched for configurable query ports.\n";
    exit 0;
}
if ($hash ne $original_hash) {
    print "ERROR: Unknown IpDrvPlus.u (sha256 ${hash}); cannot configure the query port.\n";
    print "Install the XIII All-In-One Installer with 'XIII+ (Multiplayer Patch)' selected.\n";
    exit 1;
}

# UdpServerQueryPlus.PreBeginPlay contains:
#   if (BindingPort < 7000 || BindingPort > 10000) BindingPort = 7099;
# Replace the two range constants with 1 and 65535.  The fallback 7099 stays.
my $min_offset = 0x4ED7;
my $max_offset = 0x4EE4;
my $expected_min = pack('V', 7000);
my $expected_max = pack('V', 10000);
die "Unexpected IpDrvPlus.u bytes at +0x4ED7\n"
    unless substr($data, $min_offset, 4) eq $expected_min;
die "Unexpected IpDrvPlus.u bytes at +0x4EE4\n"
    unless substr($data, $max_offset, 4) eq $expected_max;

substr($data, $min_offset, 4) = pack('V', 1);
substr($data, $max_offset, 4) = pack('V', 65535);

die "IpDrvPlus.u patch verification failed\n" unless lc sha256_hex($data) eq $patched_hash;

my @stat = stat($file);
my $mode = $stat[2] & 07777;
my $backup = "${file}.orig";
open my $bak, '>:raw', $backup or die "open $backup: $!\n";
print {$bak} do {
    open my $orig, '<:raw', $backup or die "open $backup: $!\n";
    local $/;
    my $content = <$orig>;
    close $orig or die "close $backup: $!\n";
    $content;
} or die "write $backup: $!\n";
close $bak or die "close $backup: $!\n";
chmod $mode, $backup or die "chmod $backup: $!\n";

my $tmp = "${file}.tmp.$$";
open my $out, '>:raw', $tmp or die "open $tmp: $!\n";
print {$out} $data or die "write $tmp: $!\n";
close $out or die "close $tmp: $!\n";
chmod $mode, $tmp or die "chmod $tmp: $!\n";
rename $tmp, $file or die "replace $file: $!\n";

print "Patched IpDrvPlus.u for configurable query ports (backup: IpDrvPlus.u.orig).\n";
