<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class FileStorageService
{
    // NOTE: the 'local' disk already roots at storage/app/private
    // (Laravel 11 default), so all paths below are disk-relative with
    // no extra 'private/' segment. DB stores these same relative paths.
    // (The old storeOriginal() was removed: it had no callers and its
    // "documents/Y/m/d" layout disagreed with the quarantine flow.)
    public static function storeQuarantine(UploadedFile $file): string
    {
        $randomName = Str::uuid()->toString() . '.pdf';
        $path = "quarantine/{$randomName}";
        Storage::disk('local')->putFileAs('quarantine', $file, $randomName);
        return $path;
    }

    public static function moveFromQuarantine(string $quarantinePath): string
    {
        $disk = Storage::disk('local');
        $datePath = now()->format('Y/m/d');
        $filename = basename($quarantinePath);
        $newPath = "{$datePath}/{$filename}";

        if (!$disk->exists($quarantinePath)) {
            throw new \RuntimeException('Quarantined file not found');
        }

        $disk->move($quarantinePath, $newPath);

        return $newPath;
    }

    public static function storeReviewedPdf(string $content, int $documentId, int $versionId): array
    {
        $randomName = Str::uuid()->toString() . '.pdf';
        $datePath = now()->format('Y/m/d');
        $path = "reviews/{$datePath}/{$randomName}";

        Storage::disk('local')->put($path, $content);

        return [
            'path' => $path,
            'hash' => hash('sha256', $content),
        ];
    }

    public static function delete(string $path): void
    {
        Storage::disk('local')->delete($path);
    }

    public static function getPath(string $storagePath): string
    {
        return storage_path("app/private/{$storagePath}");
    }

    public static function stream(string $storagePath)
    {
        $disk = Storage::disk('local');

        if (!$disk->exists($storagePath)) {
            abort(404);
        }

        return $disk->readStream($storagePath);
    }
}
