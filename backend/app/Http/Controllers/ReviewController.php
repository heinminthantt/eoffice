<?php

namespace App\Http\Controllers;

use App\Events\DocumentReviewed;
use App\Http\Requests\StoreReviewRequest;
use App\Models\Document;
use App\Models\DocumentReview;
use App\Models\ReviewAnnotation;
use App\Services\AuditLogService;
use App\Services\FileStorageService;
use App\Services\PdfProcessingService;
use App\Jobs\ProcessReviewedPdf;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

class ReviewController extends Controller
{
    public function store(StoreReviewRequest $request, Document $document)
    {
        $this->authorize('review', $document);

        return DB::transaction(function () use ($request, $document) {
            $version = $document->currentVersion;

            if (!$version) {
                abort(400, 'No current version found');
            }

            // Concurrency check: another reviewer's saved review blocks me.
            $otherReview = DocumentReview::where('document_version_id', $version->id)
                ->whereNotNull('saved_at')
                ->where('reviewer_id', '!=', Auth::id())
                ->first();

            if ($otherReview) {
                abort(409, 'This document has already been reviewed by another administrator.');
            }

            // One review per reviewer per version: re-saving replaces my
            // previous annotations instead of stacking a second review row
            // (which left the served artifact ambiguous).
            $review = DocumentReview::where('document_version_id', $version->id)
                ->where('reviewer_id', Auth::id())
                ->whereNotNull('saved_at')
                ->first();

            if ($review) {
                ReviewAnnotation::where('document_review_id', $review->id)->delete();
                $review->update([
                    'reviewed_pdf_path' => null,
                    'reviewed_pdf_hash' => null,
                    'reviewed_pdf_status' => null,
                ]);
            } else {
                $review = DocumentReview::create([
                    'document_id' => $document->id,
                    'document_version_id' => $version->id,
                    'reviewer_id' => Auth::id(),
                    'started_at' => now(),
                ]);
            }

            $annotations = $request->input('annotations');

            foreach ($annotations as $annotation) {
                ReviewAnnotation::create([
                    'document_version_id' => $version->id,
                    'document_review_id' => $review->id,
                    'reviewer_id' => Auth::id(),
                    'page_number' => $annotation['page_number'],
                    'x' => $annotation['x'] ?? null,
                    'y' => $annotation['y'] ?? null,
                    'width' => $annotation['width'] ?? null,
                    'height' => $annotation['height'] ?? null,
                    // Contract v2: rectangle rows may omit stroke_points
                    // (geometry lives in x/y/width/height) and text rows
                    // carry text/font_size; the column stays non-null.
                    'stroke_points' => $annotation['stroke_points'] ?? [],
                    'pressure' => $annotation['pressure'] ?? null,
                    'color' => $annotation['color'],
                    'thickness' => $annotation['thickness'] ?? 1,
                    'annotation_type' => $annotation['annotation_type'],
                    'text' => $annotation['text'] ?? null,
                    'font_size' => $annotation['font_size'] ?? null,
                ]);
            }

            $review->update([
                'annotation_count' => count($annotations),
                'saved_at' => now(),
            ]);

            $document->update(['status' => 'REVIEWED']);

            // Generate reviewed PDF asynchronously
            ProcessReviewedPdf::dispatch($review->id);

            DocumentReviewed::dispatch($review);

            AuditLogService::log('REVIEW_SAVED', Auth::id(), $document->id, $version->id, [
                'review_id' => $review->id,
                'annotation_count' => count($annotations),
            ]);

            return redirect()->route('admin.inbox')
                ->with('message', 'Review saved successfully.');
        });
    }

    public function annotations(Document $document)
    {
        $this->authorize('view', $document);

        $version = $document->currentVersion;
        if (!$version) {
            return response()->json([]);
        }

        $review = DocumentReview::where('document_version_id', $version->id)
            ->whereNotNull('saved_at')
            ->orderByDesc('saved_at')
            ->orderByDesc('id')
            ->first();

        if (!$review) {
            return response()->json([]);
        }

        $annotations = ReviewAnnotation::where('document_review_id', $review->id)
            ->get();

        return response()->json($annotations);
    }
}
