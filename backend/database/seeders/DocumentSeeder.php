<?php

namespace Database\Seeders;

use App\Models\Document;
use App\Models\DocumentVersion;
use App\Models\Category;
use App\Models\Department;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;

class DocumentSeeder extends Seeder
{
    public function run(): void
    {
        $categories = Category::all();
        $uploaders = User::where('role', 'uploader')->get();

        $samples = [
            ['title' => 'Quarterly Budget Report', 'status' => 'SUBMITTED'],
            ['title' => 'Staff Recruitment Summary', 'status' => 'DRAFT'],
            ['title' => 'Server Maintenance Plan', 'status' => 'DRAFT'],
        ];

        foreach ($uploaders->take(3) as $index => $uploader) {
            $sample = $samples[$index % count($samples)];

            $doc = Document::create([
                'title' => $sample['title'],
                'department_id' => $uploader->department_id,
                'category_id' => $categories->first()->id,
                'uploader_id' => $uploader->id,
                'status' => 'DRAFT',
            ]);

            $version = $this->createVersion($doc, $uploader, $sample['title']);

            if ($sample['status'] === 'SUBMITTED') {
                $now = now();
                $doc->update(['status' => 'SUBMITTED', 'submitted_at' => $now]);
                $version->update(['submitted_at' => $now]);
            }

            $doc->update(['current_version_id' => $version->id]);
        }
    }

    private function createVersion(Document $doc, User $uploader, string $label): DocumentVersion
    {
        // Write a real PDF into permanent private storage so it can be viewed
        $randomName = \Illuminate\Support\Str::uuid()->toString() . '.pdf';
        $datePath = now()->format('Y/m/d');
        $storagePath = "{$datePath}/{$randomName}";

        // The 'local' disk already roots at storage/app/private, so the
        // DB-relative path is used as-is (an extra private/ prefix here
        // landed seeded PDFs in private/private/… and they 404'd).
        Storage::disk('local')->put(
            $storagePath,
            \App\Support\SamplePdf::build($label)
        );

        $fullPath = Storage::disk('local')->path($storagePath);

        return DocumentVersion::create([
            'document_id' => $doc->id,
            'version_number' => 1,
            'original_filename' => \Illuminate\Support\Str::slug($label) . '.pdf',
            'storage_path' => $storagePath,
            'mime_type' => 'application/pdf',
            'file_size' => filesize($fullPath),
            'sha256_hash' => hash_file('sha256', $fullPath),
            'security_status' => 'AVAILABLE',
            'uploaded_by' => $uploader->id,
            'uploaded_at' => now(),
        ]);
    }
}
