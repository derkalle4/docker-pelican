#!/usr/bin/perl
# Create System/Server.ini from System/XIII.ini when missing, apply the panel
# port, remove the dead Ubisoft master server actors, and configure the
# InsideXIII master server in online mode.
use strict;
use warnings;

my ($system_dir, $port, $online) = @ARGV;
die "usage: $0 <system-dir> <port> <online:0|1>\n" unless defined $system_dir && defined $port && defined $online;

my $ini      = "$system_dir/Server.ini";
my $template = "$system_dir/XIII.ini";

sub read_file {
    my ($path) = @_;
    open my $fh, '<:raw', $path or die "open $path: $!\n";
    local $/;
    my $content = <$fh>;
    close $fh or die "close $path: $!\n";
    return $content;
}

my $text;
my $created = 0;
if (-f $ini) {
    $text = read_file($ini);
} elsif (-f $template) {
    $text = read_file($template);
    $created = 1;
} else {
    print "WARNING: Neither System/Server.ini nor System/XIII.ini exists; skipping ini setup.\n";
    exit 0;
}

$text =~ s/\r\n/\n/g;
$text =~ s/\r/\n/g;
my @lines = split /\n/, $text, -1;
pop @lines if @lines && $lines[-1] eq '';

# The Ubisoft master server has been offline since 2012.
@lines = grep { !/^\s*;?ServerActors=IpDrv(?:Plus)?\.(?:RegisterServerToUbiCom|MasterServerUplink)(?:\s|$)/ } @lines;
@lines = grep { !/^\s*;?ServerActors=IpDrvPlus\.MasterServerUplink(?:\s|$)/ } @lines if !$online;

sub section_range {
    my ($lines, $header) = @_;
    my $start;
    for my $i (0 .. $#$lines) {
        if ($lines->[$i] eq $header) {
            $start = $i;
            last;
        }
    }
    return unless defined $start;

    my $end = $start + 1;
    $end++ while $end <= $#$lines && $lines->[$end] !~ /^\[/;
    return ($start, $end);
}

sub set_value {
    my ($lines, $section, $key, $value) = @_;
    my $header = "[$section]";
    my ($start, $end) = section_range($lines, $header);
    if (!defined $start) {
        push @$lines, $header, "$key=$value";
        return;
    }

    for my $i ($start + 1 .. $end - 1) {
        if ($lines->[$i] =~ /^\Q$key\E=/) {
            $lines->[$i] = "$key=$value";
            return;
        }
    }

    my $at = $end;
    $at-- while $at > $start + 1 && $lines->[$at - 1] =~ /^\s*$/;
    splice @$lines, $at, 0, "$key=$value";
}

sub ensure_actor {
    my ($lines, $section, $entry) = @_;
    return if grep { /^\s*\Q$entry\E\s*$/ } @$lines;

    my $header = "[$section]";
    my ($start) = section_range($lines, $header);
    if (!defined $start) {
        push @$lines, $header, $entry;
        return;
    }
    splice @$lines, $start + 1, 0, $entry;
}

set_value(\@lines, 'URL', 'Port', $port) if $port =~ /^\d+$/;

if ($online) {
    ensure_actor(\@lines, 'Engine.GameEngine', 'ServerActors=IpDrvPlus.MasterServerUplink');
    set_value(\@lines, 'LibHTTP.HttpSock', 'sHostname', 'master.insidexiii.com');
}

my @stat = -f $ini ? stat($ini) : ();
my $mode = @stat ? ($stat[2] & 07777) : 0644;
my $tmp = "$ini.tmp.$$";
my $content = join("\n", @lines) . "\n";
open my $out, '>:raw', $tmp or die "open $tmp: $!\n";
print({$out} $content) or do { close $out; unlink $tmp; die "write $tmp: $!\n" };
close $out or do { unlink $tmp; die "close $tmp: $!\n" };
chmod $mode, $tmp or do { unlink $tmp; die "chmod $tmp: $!\n" };
rename $tmp, $ini or do { unlink $tmp; die "replace $ini: $!\n" };

print "Created System/Server.ini from System/XIII.ini.\n" if $created;
