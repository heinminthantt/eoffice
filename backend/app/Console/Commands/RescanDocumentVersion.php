<?php

namespace App\Console\Commands;

use App\Jobs\ScanUploadedDocument;
use App\Models\DocumentVersion;
use Illuminate\Console\Command;

class RescanDocumentVersion extends Command
{
    protected $signature = 'documents:rescan
        {version_id? : ID of the document version to rescan}
        {--stuck : Requeue every version stuck in SCANNING}';

    protected $description = 'Requeue the virus scan for a document version stuck in QUARANTINED/SCANNING';

    public function handle(): int
    {
        $versions = collect();

        if ($this->option('stuck')) {
            $versions = DocumentVersion::where('security_status', 'SCANNING')->get();
            if ($versions->isEmpty()) {
                $this->info('No versions stuck in SCANNING.');
            }
        } elseif ($this->argument('version_id')) {
            $version = DocumentVersion::find($this->argument('version_id'));
            if (!$version) {
                $this->error('Version not found.');

                return self::FAILURE;
            }
            $versions = collect([$version]);
        } else {
            $this->error('Give a version_id or --stuck.');

            return self::FAILURE;
        }

        foreach ($versions as $version) {
            if (!in_array($version->security_status, ['QUARANTINED', 'SCANNING'], true)) {
                $this->warn("Version {$version->id}: status {$version->security_status} is final, skipped.");

                continue;
            }

            $version->update(['security_status' => 'QUARANTINED']);
            ScanUploadedDocument::dispatch($version->id);
            $this->info("Version {$version->id}: rescan queued.");
        }

        return self::SUCCESS;
    }
}
