<?php

namespace App\Console\Commands;

use App\Services\WireGuardService;
use Illuminate\Console\Command;

class ExportWireGuardPeers extends Command
{
    protected $signature = 'wg:export';
    protected $description = 'Print active WireGuard [Peer] blocks for the host to syncconf';

    public function handle(): int
    {
        $this->line(WireGuardService::exportPeerBlocks());
        return 0;
    }
}
