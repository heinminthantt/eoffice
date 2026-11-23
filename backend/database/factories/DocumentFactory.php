<?php

namespace Database\Factories;

use App\Models\Category;
use App\Models\Department;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends \Illuminate\Database\Eloquent\Factories\Factory<\App\Models\Document>
 */
class DocumentFactory extends Factory
{
    public function definition(): array
    {
        return [
            'title' => fake()->sentence(3),
            // Reuse (or create once) a generic department/category so the
            // factory works on an empty test database without seeders.
            'department_id' => fn () => Department::firstOrCreate(
                ['code' => 'GEN'],
                ['name' => 'General', 'sort_order' => 0, 'is_active' => true]
            )->id,
            'category_id' => fn () => Category::firstOrCreate(
                ['code' => 'NORMAL'],
                ['name' => 'Normal', 'sort_order' => 0, 'is_active' => true]
            )->id,
            'uploader_id' => User::factory(),
            'status' => 'DRAFT',
        ];
    }

    public function submitted(): static
    {
        return $this->state(fn (array $attributes) => [
            'status' => 'SUBMITTED',
            'submitted_at' => now(),
        ]);
    }
}
