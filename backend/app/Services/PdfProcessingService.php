<?php

namespace App\Services;

use App\Models\DocumentReview;
use App\Services\Pdf\ReviewPdf;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;

class PdfProcessingService
{
    private const HIGHLIGHTER_ALPHA = 0.62;

    public static function generateReviewedPdf(DocumentReview $review): array
    {
        $version = $review->documentVersion;
        $disk = Storage::disk('local');
        $diskPath = $version->storage_path;

        if (!$disk->exists($diskPath)) {
            throw new \RuntimeException('Original PDF not found');
        }

        // Work from the file on disk, never by loading the whole PDF into a
        // string: FPDI imports pages straight from a file path, so peak
        // memory is the output document plus one page at a time instead of
        // original + downgraded + flattened copies (up to 3 x 50 MB).
        $sourcePath = $disk->path($diskPath);
        $annotations = $review->annotations()->orderBy('page_number')->get();

        $downgradedPath = null;
        try {
            try {
                $content = self::flatten($sourcePath, $annotations);
            } catch (\Throwable $e) {
                Log::warning('PDF flattening failed, attempting qpdf downgrade', [
                    'review_id' => $review->id,
                    'error' => $e->getMessage(),
                ]);

                $downgradedPath = self::tryQpdfDowngrade($sourcePath);

                if ($downgradedPath !== null) {
                    try {
                        $content = self::flatten($downgradedPath, $annotations);
                    } catch (\Throwable $retryError) {
                        Log::warning('PDF flattening failed after qpdf downgrade', [
                            'review_id' => $review->id,
                            'error' => $retryError->getMessage(),
                        ]);
                        $content = null;
                    }
                } else {
                    $content = null;
                }
            }

            if ($content === null) {
                // Flattening failed even after the qpdf fallback. Do NOT store
                // the untouched original as the "reviewed" artifact: callers
                // record an explicit FAILED status and no artifact is served.
                // Annotations remain persisted in the database layer, so a
                // later retry can regenerate the artifact from them.
                Log::error('PDF flattening failed; no reviewed artifact stored', [
                    'review_id' => $review->id,
                ]);

                return [
                    'path' => null,
                    'hash' => null,
                    'status' => 'FAILED',
                    'error' => 'PDF flattening failed (including after qpdf downgrade).',
                ];
            }
        } finally {
            if ($downgradedPath !== null) {
                @unlink($downgradedPath);
            }
        }

        $stored = FileStorageService::storeReviewedPdf(
            $content,
            $review->document_id,
            $review->document_version_id
        );

        return $stored + ['status' => 'GENERATED', 'error' => null];
    }

    private static function flatten(string $sourcePath, $annotations): string
    {
        $pdf = new ReviewPdf('P', 'pt');

        // File-based source: FPDI's parser reads pages on demand from disk
        // instead of holding a full in-memory copy of the original.
        $pageCount = $pdf->setSourceFile($sourcePath);

        $byPage = [];
        foreach ($annotations as $ann) {
            if ($ann->annotation_type === 'eraser') {
                continue;
            }
            $byPage[(int) $ann->page_number][] = $ann;
        }

        for ($i = 1; $i <= $pageCount; $i++) {
            $templateId = $pdf->importPage($i);
            $size = $pdf->getTemplateSize($templateId);

            $orientation = $size['width'] > $size['height'] ? 'L' : 'P';
            $pdf->AddPage($orientation, [$size['width'], $size['height']]);
            $pdf->useTemplate($templateId);

            // Highlighters render under pens so pen ink stays fully opaque.
            $pageAnnotations = $byPage[$i] ?? [];
            foreach ($pageAnnotations as $ann) {
                if ($ann->annotation_type === 'highlighter') {
                    self::drawAnnotation($pdf, $ann, (float) $size['height']);
                }
            }
            foreach ($pageAnnotations as $ann) {
                if ($ann->annotation_type !== 'highlighter') {
                    self::drawAnnotation($pdf, $ann, (float) $size['height']);
                }
            }
        }

        return $pdf->Output('S');
    }

    private static function drawAnnotation(ReviewPdf $pdf, $ann, float $pageHeightPt): void
    {
        // Contract v2 types with non-stroke payloads.
        if ($ann->annotation_type === 'rectangle') {
            self::drawRectangle($pdf, $ann, $pageHeightPt);
            return;
        }
        if ($ann->annotation_type === 'text') {
            self::drawTextNote($pdf, $ann, $pageHeightPt);
            return;
        }

        $points = is_array($ann->stroke_points) ? $ann->stroke_points : json_decode((string) $ann->stroke_points, true);
        if (!is_array($points) || count($points) === 0) {
            return;
        }

        [$r, $g, $b] = self::colorToRgb((string) $ann->color);

        $width = max(0.5, (float) $ann->thickness);

        // Raw PDF operators use the bottom-left origin: flip Y once here.
        // All drawing below goes through raw ops (never FPDF's Line(), which
        // applies its own flip against page height).
        $flipped = [];
        foreach ($points as $p) {
            if (is_array($p) && array_key_exists('x', $p) && array_key_exists('y', $p)) {
                $flipped[] = [(float) $p['x'], $pageHeightPt - (float) $p['y']];
            } elseif (is_array($p) && count($p) >= 2) {
                $flipped[] = [(float) $p[0], $pageHeightPt - (float) $p[1]];
            }
        }

        if (count($flipped) === 0) {
            return;
        }

        $isHighlighter = $ann->annotation_type === 'highlighter';

        $pdf->_out('q');
        if ($isHighlighter) {
            $pdf->setAlpha(self::HIGHLIGHTER_ALPHA, 'Multiply');
        }
        $pdf->inkStyle($r / 255, $g / 255, $b / 255, $width);

        if (!$isHighlighter && count($flipped) === 1) {
            [$x, $y] = $flipped[0];
            $pdf->filledCircle($x, $y, $width / 2);
        } else {
            // Round end caps so split strokes keep clean eraser edges.
            if (!$isHighlighter) {
                [$fx, $fy] = $flipped[0];
                [$lx, $ly] = $flipped[count($flipped) - 1];
                $pdf->filledCircle($fx, $fy, $width / 2);
                $pdf->filledCircle($lx, $ly, $width / 2);
            }
            $pdf->strokeSmoothed($flipped);
        }

        if ($isHighlighter) {
            $pdf->setAlpha(1.0);
        }
        $pdf->_out('Q');
    }

    private static function drawRectangle(ReviewPdf $pdf, $ann, float $pageHeightPt): void
    {
        if ($ann->x === null || $ann->y === null || $ann->width === null || $ann->height === null) {
            return;
        }
        [$r, $g, $b] = self::colorToRgb((string) $ann->color);
        $width = max(0.5, (float) ($ann->thickness ?? 2));

        // Stored rect is top-left origin; PDF rect op wants the lower-left
        // corner in bottom-left origin.
        $x = (float) $ann->x;
        $lowerY = $pageHeightPt - (float) $ann->y - (float) $ann->height;

        $pdf->_out('q');
        $pdf->inkStyle($r / 255, $g / 255, $b / 255, $width);
        $pdf->_out(sprintf('%F %F %F %F re S', $x, $lowerY, (float) $ann->width, (float) $ann->height));
        $pdf->_out('Q');
    }

    private static function drawTextNote(ReviewPdf $pdf, $ann, float $pageHeightPt): void
    {
        if ($ann->x === null || $ann->y === null) {
            return;
        }
        [$r, $g, $b] = self::colorToRgb((string) $ann->color);
        $x = (float) $ann->x;
        $y = (float) $ann->y;
        $size = max(6.0, min(72.0, (float) ($ann->font_size ?? 16)));

        // Note marker: a filled square at the anchor so the note's
        // position survives flattening even when its text cannot render.
        $pdf->_out('q');
        $pdf->_out(sprintf('%.3F %.3F %.3F rg', $r / 255, $g / 255, $b / 255));
        $pdf->_out(sprintf('%F %F %F %F re f', $x, $pageHeightPt - $y - 10, 10.0, 10.0));
        $pdf->_out('Q');

        // Text itself only when it is printable ASCII: FPDF's core
        // helvetica has no Burmese (or any complex-script) glyphs and no
        // shaping, so non-ASCII notes flatten as the marker alone and the
        // full text remains in the review record. (Spec §2.3 fallback:
        // server-side image rendering is a later spike, not faked here.)
        $text = (string) ($ann->text ?? '');
        if ($text !== '' && preg_match('/^[\x20-\x7E]+$/', $text)) {
            $pdf->SetFont('helvetica', '', $size);
            $pdf->SetTextColor($r, $g, $b);
            // FPDF Text() takes a baseline in top-left origin — the same
            // space the client stores — offset right of the marker.
            $pdf->Text($x + 14, $y + $size, $text);
        }
    }

    private static function colorToRgb(string $color): array
    {
        $hex = ltrim(trim($color), '#');
        if (preg_match('/^([0-9a-f]{3})$/i', $hex)) {
            $hex = $hex[0].$hex[0].$hex[1].$hex[1].$hex[2].$hex[2];
        }
        if (!preg_match('/^([0-9a-f]{6})$/i', $hex)) {
            return [17, 24, 39];
        }

        return [
            hexdec(substr($hex, 0, 2)),
            hexdec(substr($hex, 2, 2)),
            hexdec(substr($hex, 4, 2)),
        ];
    }

    /**
     * FPDI's free parser cannot read PDF 1.5+ cross-reference/object streams.
     * If the system has qpdf available, rewrite the file without them so it
     * becomes parseable. File-in/file-out: returns the temp output path (the
     * caller deletes it), or null when qpdf is unavailable or fails.
     */
    private static function tryQpdfDowngrade(string $sourcePath): ?string
    {
        $qpdf = trim((string) shell_exec('command -v qpdf 2>/dev/null'));
        if ($qpdf === '') {
            return null;
        }

        $tmpDir = storage_path('app/private/tmp');
        if (!is_dir($tmpDir)) {
            mkdir($tmpDir, 0770, true);
        }

        $out = $tmpDir.'/'.uniqid('out_', true).'.pdf';

        $cmd = [
            escapeshellarg($qpdf),
            '--object-streams=disable',
            '--decrypt',
            escapeshellarg($sourcePath),
            escapeshellarg($out),
        ];

        $process = proc_open(implode(' ', $cmd), [1 => ['pipe', 'w'], 2 => ['pipe', 'w']], $pipes);
        if (!is_resource($process)) {
            return null;
        }

        $stderr = stream_get_contents($pipes[2]);
        fclose($pipes[1]);
        fclose($pipes[2]);
        $code = proc_close($process);

        if ($code !== 0 || !file_exists($out)) {
            Log::warning('qpdf downgrade failed', ['exit_code' => $code, 'stderr' => mb_substr((string) $stderr, 0, 300)]);
            @unlink($out);

            return null;
        }

        return $out;
    }

    public static function validatePdf(string $path): bool
    {
        if (!is_file($path) || filesize($path) > 50 * 1024 * 1024) {
            return false;
        }
        $handle = fopen($path, 'rb');
        if (!$handle) {
            return false;
        }

        $header = fread($handle, 5);
        if ($header !== '%PDF-') {
            fclose($handle);
            return false;
        }
        // Trailer check rejects truncated / non-PDF uploads masquerading by header.
        $size = fstat($handle)['size'] ?? 0;
        if ($size <= 1024) {
            rewind($handle);
            $tail = stream_get_contents($handle);
        } else {
            fseek($handle, -1024, SEEK_END);
            $tail = stream_get_contents($handle);
        }
        fclose($handle);

        return str_contains((string) $tail, '%%EOF');
    }

    public static function calculateHash(string $path): string
    {
        return hash_file('sha256', $path);
    }
}
