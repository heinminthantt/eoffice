<?php

namespace Database\Seeders;

use App\Models\Department;
use Illuminate\Database\Seeder;

class DepartmentSeeder extends Seeder
{
    public function run(): void
    {
        $departments = [
            ['name' => 'Finance', 'code' => 'FIN', 'sort_order' => 1],
            ['name' => 'Human Resources', 'code' => 'HR', 'sort_order' => 2],
            ['name' => 'Information Technology', 'code' => 'IT', 'sort_order' => 3],
            ['name' => 'Administration', 'code' => 'ADM', 'sort_order' => 4],
            ['name' => 'Planning', 'code' => 'PLAN', 'sort_order' => 5],
        ];

        foreach ($departments as $dept) {
            Department::create($dept);
        }
    }
}
