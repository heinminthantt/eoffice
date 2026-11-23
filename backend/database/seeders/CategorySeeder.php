<?php

namespace Database\Seeders;

use App\Models\Category;
use Illuminate\Database\Seeder;

class CategorySeeder extends Seeder
{
    public function run(): void
    {
        $categories = [
            ['name' => 'Urgent', 'code' => 'URGENT', 'sort_order' => 1],
            ['name' => 'Medium', 'code' => 'MEDIUM', 'sort_order' => 2],
            ['name' => 'Normal', 'code' => 'NORMAL', 'sort_order' => 3],
        ];

        foreach ($categories as $cat) {
            Category::create($cat);
        }
    }
}
