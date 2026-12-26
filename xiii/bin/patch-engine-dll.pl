#!/usr/bin/perl
# Patch XIII's Engine.dll so UCC.exe server does not dereference Client==NULL
# in UGameEngine::Init. Only the known XIII patch 1.3/1.4 build is handled.
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);

my $original_hash = '92839b5036c001b267f29654930facabdeaf3ae3ebb15ac531d5c3dd0757312c';
my $patched_hash  = '3bc904e971d824e4000734c4f464c126eb9b8f3d12dd0e944f9f36e0523bc710';

my $dll = $ARGV[0];
die "usage: $0 <path-to-Engine.dll>\n" unless defined $dll && -f $dll;

open my $in, '<:raw', $dll or die "open $dll: $!\n";
local $/;
my $original = <$in>;
close $in or die "close $dll: $!\n";

my $hash = lc sha256_hex($original);
if ($hash eq $patched_hash) {
    print "Engine.dll is already patched for dedicated servers.\n";
    exit 0;
}
if ($hash ne $original_hash) {
    print "WARNING: Unknown Engine.dll (sha256 ${hash}); not patching it.\n";
    print "WARNING: UCC server may crash in UGameEngine::Init unless this file is already fixed.\n";
    exit 0;
}

my $data = $original;

# File offset == RVA for the .text section (VirtualAddress 0x1000 -> PointerToRawData 0x1000).
my $site = 0x79EA0;
my $cave = 0x16CA50;
my $back = 0x79EA8;
my $skip = 0x79ED0;

sub rel32 {
    my ($from, $to) = @_;
    return pack('l<', $to - $from);
}

die "Engine.dll is too small\n" unless length($data) >= $cave + 25;

my $expected_site = pack('C*', 0x8B, 0x4B, 0x4C, 0x8B, 0x51, 0x2C, 0x8B, 0x02);
die "Unexpected bytes at Engine.dll+0x79EA0\n"
    unless substr($data, $site, length($expected_site)) eq $expected_site;
die "Engine.dll code cave is not empty\n"
    unless substr($data, $cave, 25) eq ("\0" x 25);

# mov ecx,[ebx+4Ch] / test ecx,ecx / jz skip / mov edx,[ecx+2Ch] /
# mov eax,[edx] / jmp back / skip: add esp,0Ch / jmp past viewport calls
my $code = pack('C*', 0x8B, 0x4B, 0x4C, 0x85, 0xC9, 0x74, 0x0A, 0x8B, 0x51, 0x2C, 0x8B, 0x02)
    . "\xE9" . rel32($cave + 17, $back)
    . pack('C*', 0x83, 0xC4, 0x0C)
    . "\xE9" . rel32($cave + 25, $skip);
die "Internal error: unexpected patch length\n" unless length($code) == 25;

my $jump = "\xE9" . rel32($site + 5, $cave) . pack('C*', 0x90, 0x90, 0x90);
die "Internal error: unexpected jump length\n" unless length($jump) == 8;

# Grow .text's VirtualSize so the code cave is mapped from the file.
my $pe = unpack('V', substr($data, 0x3C, 4));
die "Invalid PE header offset\n" if $pe + 24 > length($data);
my $opt_size = unpack('v', substr($data, $pe + 20, 2));
my $sections = $pe + 24 + $opt_size;
die "Invalid section table\n" if $sections + 40 > length($data);
die "Engine.dll: first section is not .text\n"
    unless substr($data, $sections, 5) eq ".text";

my $new_vsize = $cave + length($code) - 0x1000;
substr($data, $sections + 8, 4) = pack('V', $new_vsize);
substr($data, $site, length($jump)) = $jump;
substr($data, $cave, length($code)) = $code;

die "Engine.dll patch verification failed\n" unless lc sha256_hex($data) eq $patched_hash;

my @stat = stat($dll);
my $mode = $stat[2] & 07777;
my $backup = "${dll}.orig";
open my $bak, '>:raw', $backup or die "open $backup: $!\n";
print {$bak} $original or die "write $backup: $!\n";
close $bak or die "close $backup: $!\n";
chmod $mode, $backup or die "chmod $backup: $!\n";

my $tmp = "${dll}.tmp.$$";
open my $out, '>:raw', $tmp or die "open $tmp: $!\n";
print({$out} $data) or do { close $out; unlink $tmp; die "write $tmp: $!\n" };
close $out or do { unlink $tmp; die "close $tmp: $!\n" };
chmod $mode, $tmp or do { unlink $tmp; die "chmod $tmp: $!\n" };
rename $tmp, $dll or do { unlink $tmp; die "replace $dll: $!\n" };

print "Patched Engine.dll for dedicated-server use (backup: System/Engine.dll.orig).\n";
