#!/usr/bin/perl
# Rebuild System/Server.ini from System/XIII.ini on every start, apply the
# panel game and query ports, and configure the InsideXIII server actors.
use strict;
use warnings;

my ($system_dir, $game_port, $query_port, $online) = @ARGV;
die "usage: $0 <system-dir> <game-port> <query-port> <online:0|1>\n"
    unless defined $system_dir && defined $game_port && defined $query_port && defined $online;
die "Invalid game port: $game_port\n"
    unless $game_port =~ /^\d+$/ && $game_port >= 1 && $game_port <= 65535;
die "Invalid query port: $query_port\n"
    unless $query_port =~ /^\d+$/ && $query_port >= 1 && $query_port <= 65535;

# The panel provides the passwords as environment variables.
my $game_password  = $ENV{SERVER_PASSWORD} // '';
my $admin_password = $ENV{ADMIN_PASSWORD}  // '';
$game_password  =~ s/[\r\n]//g;
$admin_password =~ s/[\r\n]//g;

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

if (!-f $template) {
    die "ERROR: System/XIII.ini not found; install the GOG release with the XIII All-In-One Installer.\n";
}
my $text = read_file($template);

$text =~ s/\r\n/\n/g;
$text =~ s/\r/\n/g;
my @lines = split /\n/, $text, -1;
pop @lines if @lines && $lines[-1] eq '';

# Remove the dead Ubisoft master server actors and any old query/list actors.
# They are recreated below with the exact classes and ports from the egg.
@lines = grep {
    !/^\s*;?ServerActors=IpDrv(?:Plus)?\.(?:RegisterServerToUbiCom|MasterServerUplink|UdpServerQuery|UdpServerQueryPlus)(?:\s|$)/
} @lines;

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

set_value(\@lines, 'URL', 'Port', $game_port);

# Set both passwords explicitly so empty panel values clear stale template values.
# GamePassword protects joining; AdminPassword only grants admin rights and must
# not make the server private on its own.
set_value(\@lines, 'Engine.AccessControl', 'GamePassword', $game_password);
set_value(\@lines, 'Engine.AccessControl', 'AdminPassword', $admin_password);

# Use the configurable query actor from IpDrvPlus.u. The entrypoint patches it
# so any valid port (including the default game port + 1) can be bound.
ensure_actor(\@lines, 'Engine.GameEngine', 'ServerActors=IpDrv.UdpBeacon');
ensure_actor(\@lines, 'Engine.GameEngine', 'ServerActors=IpDrvPlus.UdpServerQueryPlus');
set_value(\@lines, 'IpDrvPlus.UdpServerQueryPlus', 'BindingPort', $query_port);
set_value(\@lines, 'IpDrvPlus.UdpServerQueryPlus', 'GameName', 'XIII');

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

print "Configured System/Server.ini (game port $game_port, query port $query_port, online $online).\n";
