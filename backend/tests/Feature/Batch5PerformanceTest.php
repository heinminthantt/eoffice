<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Department;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

/**
 * Batch 5 (performance) contracts:
 * - GET /documents/meta serves both filter lists in one lightweight JSON
 *   response (R-5), instead of the client fetching full /documents pages.
 * - The admin users JSON branch carries departments + holder alongside the
 *   paginator (I-1), and the Inertia branch paginates like the JSON one (P-2).
 */
class Batch5PerformanceTest extends TestCase
{
    use RefreshDatabase;

    private User $sysadmin;
    private User $admin;
    private User $financeUser;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed();
        $this->sysadmin = User::where('email', 'sysadmin@sdr.local')->firstOrFail();
        $this->admin = User::where('email', 'admin@sdr.local')->firstOrFail();
        $this->financeUser = User::where('email', 'fin@sdr.local')->firstOrFail();
    }

    public function test_documents_meta_returns_categories_and_departments_in_one_response(): void
    {
        $response = $this->actingAs($this->financeUser)->get(route('documents.meta'));

        $response->assertOk();
        $response->assertJsonStructure([
            'categories' => [['id', 'name', 'code']],
            'departments' => [['id', 'name', 'code']],
        ]);
        $this->assertSame(
            Category::where('is_active', true)->count(),
            count($response->json('categories'))
        );
        $this->assertSame(
            Department::where('is_active', true)->count(),
            count($response->json('departments'))
        );
    }

    public function test_documents_meta_requires_authentication(): void
    {
        $this->get(route('documents.meta'))->assertRedirect(route('login'));
    }

    public function test_admin_users_json_branch_includes_departments_with_holder(): void
    {
        $response = $this->actingAs($this->sysadmin)->getJson(route('admin.users.index'));

        $response->assertOk();
        // Paginator envelope is preserved…
        $response->assertJsonStructure([
            'data' => [['id', 'name', 'email', 'role']],
            'total',
            'per_page',
            // …and departments + holder now ship in the same response.
            'departments' => [['id', 'name', 'code', 'holder']],
        ]);
        $this->assertSame(20, $response->json('per_page'));

        // The seeded admin holds every department, so each holder names them.
        foreach ($response->json('departments') as $department) {
            $this->assertNotNull($department['holder'], 'Every seeded department should have a holder');
            $this->assertSame($this->admin->id, $department['holder']['admin_id']);
            $this->assertSame($this->admin->name, $department['holder']['admin_name']);
        }
    }

    public function test_admin_users_inertia_branch_is_paginated_and_carries_departments(): void
    {
        $response = $this->actingAs($this->sysadmin)->get(route('admin.users.index'));

        $response->assertInertia(fn ($page) => $page
            ->component('Admin/Users/Index')
            ->has('users.data')
            ->has('users.total')
            ->has('departments')
        );
    }
}
