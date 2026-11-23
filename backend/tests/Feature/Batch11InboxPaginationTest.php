<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Department;
use App\Models\Document;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Batch 11 (P-1 remainder): the admin inbox serves a server-paginated
 * JSON mode when a JSON client sends search/page/per_page, and keeps the
 * legacy Inertia response byte-compatible when it does not.
 */
class Batch11InboxPaginationTest extends TestCase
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

    private function makeDocument(string $title, string $status, string $deptCode, string $catCode, string $submittedAt): Document
    {
        return Document::create([
            'title' => $title,
            'department_id' => Department::where('code', $deptCode)->firstOrFail()->id,
            'category_id' => Category::where('code', $catCode)->firstOrFail()->id,
            'uploader_id' => $this->financeUser->id,
            'status' => $status,
            'submitted_at' => $submittedAt,
        ]);
    }

    public function test_paginated_shape_paging_and_ordering(): void
    {
        // 12 action docs in Finance/Urgent, submitted an hour apart.
        for ($i = 1; $i <= 12; $i++) {
            $this->makeDocument("Urgent doc {$i}", 'SUBMITTED', 'FIN', 'URGENT', now()->subHours(20 - $i)->toDateTimeString());
        }
        // Newest submission overall, but a lower-priority category: the
        // legacy order groups by category sort order first, so it must
        // land after every Urgent doc despite being newest.
        $this->makeDocument('Newest normal doc', 'SUBMITTED', 'FIN', 'NORMAL', now()->toDateTimeString());

        $page1 = $this->actingAs($this->admin)
            ->getJson('/admin/inbox?view=action&page=1&per_page=10')
            ->assertOk()
            ->assertJsonStructure([
                'data',
                'total',
                'page',
                'per_page',
                'last_page',
                'counts' => ['categories', 'newCategories', 'departments', 'newDepartments'],
                'viewCounts' => ['action', 'archive'],
                'categories',
                'departments',
                'unreadNotificationsCount',
            ])
            ->assertJsonPath('total', 13)
            ->assertJsonPath('page', 1)
            ->assertJsonPath('per_page', 10)
            ->assertJsonPath('last_page', 2);

        $this->assertCount(10, $page1->json('data'));
        // Category order wins over recency: first item is an Urgent doc.
        $this->assertSame('URGENT', $page1->json('data.0.category.code'));

        $page2 = $this->actingAs($this->admin)
            ->getJson('/admin/inbox?view=action&page=2&per_page=10')
            ->assertOk()
            ->assertJsonPath('total', 13);

        $this->assertCount(3, $page2->json('data'));
        // The Normal doc is the very last item of the flattened order.
        $this->assertSame('Newest normal doc', $page2->json('data.2.title'));
    }

    public function test_search_narrows_results_and_counts_follow_the_search_term(): void
    {
        $this->makeDocument('Alpha Report', 'SUBMITTED', 'FIN', 'URGENT', now()->subHour()->toDateTimeString());
        $this->makeDocument('Beta Report', 'SUBMITTED', 'HR', 'NORMAL', now()->subHour()->toDateTimeString());
        // Department-name search: "Finance" only matches via the department.
        $this->makeDocument('Gamma Memo', 'SUBMITTED', 'FIN', 'NORMAL', now()->subHour()->toDateTimeString());

        $alpha = $this->actingAs($this->admin)
            ->getJson('/admin/inbox?view=action&search=Alpha&page=1&per_page=10')
            ->assertOk()
            ->assertJsonPath('total', 1)
            ->assertJsonPath('data.0.title', 'Alpha Report');

        // Counts are per-status totals for the current search term.
        $this->assertSame(1, $alpha->json('viewCounts.action'));
        $this->assertSame(1, $alpha->json('counts.categories.URGENT'));

        $byDepartment = $this->actingAs($this->admin)
            ->getJson('/admin/inbox?view=action&search=Finance&page=1&per_page=10')
            ->assertOk()
            ->assertJsonPath('total', 2);

        $this->assertSame('Gamma Memo', collect($byDepartment->json('data'))->firstWhere('title', 'Gamma Memo')['title']);
    }

    public function test_counts_are_not_narrowed_by_page_or_category_filter(): void
    {
        for ($i = 1; $i <= 3; $i++) {
            $this->makeDocument("Urgent {$i}", 'SUBMITTED', 'FIN', 'URGENT', now()->subHours($i)->toDateTimeString());
        }
        for ($i = 1; $i <= 2; $i++) {
            $this->makeDocument("Normal {$i}", 'SUBMITTED', 'FIN', 'NORMAL', now()->subHours($i)->toDateTimeString());
        }

        $res = $this->actingAs($this->admin)
            ->getJson('/admin/inbox?view=action&category=URGENT&page=1&per_page=1')
            ->assertOk()
            // The page itself is narrowed by the category filter...
            ->assertJsonPath('total', 3);

        $this->assertCount(1, $res->json('data'));
        // ...but the badges still show the whole view's totals.
        $this->assertSame(3, $res->json('counts.categories.URGENT'));
        $this->assertSame(2, $res->json('counts.categories.NORMAL'));
        $this->assertSame(5, $res->json('counts.departments.FIN'));
        $this->assertSame(5, $res->json('viewCounts.action'));
    }

    public function test_legacy_inertia_response_is_unchanged_without_pagination_params(): void
    {
        $this->makeDocument('Legacy Doc', 'SUBMITTED', 'FIN', 'URGENT', now()->toDateTimeString());

        $this->actingAs($this->admin)
            ->get('/admin/inbox')
            ->assertOk()
            ->assertInertia(fn ($page) => $page
                ->component('Admin/Inbox')
                ->has('groupedDocuments')
                ->has('counts')
                ->has('viewCounts')
                ->missing('data')
            );
    }
}
