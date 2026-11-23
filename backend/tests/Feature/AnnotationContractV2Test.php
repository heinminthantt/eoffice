<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Document;
use App\Models\ReviewAnnotation;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/**
 * Annotation contract v2 (Batch 9): the review endpoint accepts the new
 * line / rectangle / text types with per-type validation, while v1 pen
 * payloads keep saving exactly as before.
 */
class AnnotationContractV2Test extends TestCase
{
    use RefreshDatabase;

    private User $admin;
    private User $financeUser;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
        $this->admin = User::where('email', 'admin@sdr.local')->firstOrFail();
        $this->financeUser = User::where('email', 'fin@sdr.local')->firstOrFail();
    }

    private function submittedDocument(string $title): Document
    {
        Storage::fake('local');
        $category = Category::where('code', 'URGENT')->firstOrFail();

        $this->actingAs($this->financeUser)->post(route('documents.store'), [
            'title' => $title,
            'category_id' => $category->id,
            'department_id' => $this->financeUser->department_id,
            'pdf_file' => UploadedFile::fake()->createWithContent(
                'doc.pdf',
                \App\Support\SamplePdf::build('Doc', 1)
            ),
        ])->assertRedirect();

        $doc = Document::where('title', $title)->firstOrFail();
        $this->actingAs($this->financeUser)
            ->post(route('documents.submit', $doc->public_id))
            ->assertRedirect();

        return $doc->fresh();
    }

    private function postReview(Document $doc, array $annotations)
    {
        return $this->actingAs($this->admin)->post(
            route('admin.reviews.store', $doc->public_id),
            ['annotations' => $annotations]
        );
    }

    public function test_line_is_accepted_and_stored_as_line(): void
    {
        $doc = $this->submittedDocument('V2 Line Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [['x' => 10, 'y' => 10], ['x' => 200, 'y' => 10]],
            'color' => '#2563eb',
            'thickness' => 3,
            'annotation_type' => 'line',
        ]])->assertRedirect();

        $ann = ReviewAnnotation::where('annotation_type', 'line')->firstOrFail();
        $this->assertCount(2, $ann->stroke_points);
    }

    public function test_rectangle_is_accepted_with_rect_geometry(): void
    {
        $doc = $this->submittedDocument('V2 Rect Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [],
            'x' => 50,
            'y' => 60,
            'width' => 120,
            'height' => 80,
            'color' => '#2563eb',
            'thickness' => 3,
            'annotation_type' => 'rectangle',
        ]])->assertRedirect();

        $ann = ReviewAnnotation::where('annotation_type', 'rectangle')->firstOrFail();
        $this->assertEqualsWithDelta(120.0, (float) $ann->width, 0.001);
        $this->assertEqualsWithDelta(80.0, (float) $ann->height, 0.001);
    }

    public function test_text_note_is_accepted_with_text_payload(): void
    {
        $doc = $this->submittedDocument('V2 Text Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [],
            'x' => 40,
            'y' => 90,
            'color' => '#111827',
            'thickness' => 16,
            'annotation_type' => 'text',
            'text' => 'Please re-check this total',
            'font_size' => 16,
        ]])->assertRedirect();

        $ann = ReviewAnnotation::where('annotation_type', 'text')->firstOrFail();
        $this->assertSame('Please re-check this total', $ann->text);
        $this->assertEqualsWithDelta(16.0, (float) $ann->font_size, 0.001);
    }

    public function test_rectangle_without_width_is_rejected(): void
    {
        $doc = $this->submittedDocument('V2 Bad Rect Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [],
            'x' => 50,
            'y' => 60,
            'height' => 80,
            'color' => '#2563eb',
            'thickness' => 3,
            'annotation_type' => 'rectangle',
        ]])->assertSessionHasErrors('annotations.0.width');

        $this->assertSame(0, ReviewAnnotation::count());
    }

    public function test_text_note_with_overlong_text_is_rejected(): void
    {
        $doc = $this->submittedDocument('V2 Long Text Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [],
            'x' => 40,
            'y' => 90,
            'color' => '#111827',
            'thickness' => 16,
            'annotation_type' => 'text',
            'text' => str_repeat('a', 501),
            'font_size' => 16,
        ]])->assertSessionHasErrors('annotations.0.text');

        $this->assertSame(0, ReviewAnnotation::count());
    }

    public function test_line_with_wrong_point_count_is_rejected(): void
    {
        $doc = $this->submittedDocument('V2 Bad Line Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [['x' => 1, 'y' => 1], ['x' => 2, 'y' => 2], ['x' => 3, 'y' => 3]],
            'color' => '#2563eb',
            'thickness' => 3,
            'annotation_type' => 'line',
        ]])->assertSessionHasErrors('annotations.0.stroke_points');

        $this->assertSame(0, ReviewAnnotation::count());
    }

    public function test_unknown_type_is_rejected(): void
    {
        $doc = $this->submittedDocument('V2 Unknown Type Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'stroke_points' => [['x' => 1, 'y' => 1]],
            'color' => '#2563eb',
            'thickness' => 3,
            'annotation_type' => 'squiggle',
        ]])->assertSessionHasErrors('annotations.0.annotation_type');

        $this->assertSame(0, ReviewAnnotation::count());
    }

    public function test_v1_pen_payload_still_saves(): void
    {
        $doc = $this->submittedDocument('V1 Pen Doc');

        $this->postReview($doc, [[
            'page_number' => 1,
            'x' => 10,
            'y' => 10,
            'width' => null,
            'height' => null,
            'stroke_points' => [['x' => 10, 'y' => 10], ['x' => 20, 'y' => 20]],
            'pressure' => null,
            'color' => '#ff0000',
            'thickness' => 2,
            'annotation_type' => 'pen',
        ]])->assertRedirect();

        $this->assertSame(1, ReviewAnnotation::where('annotation_type', 'pen')->count());
        $this->assertSame('REVIEWED', $doc->fresh()->status);
    }
}
