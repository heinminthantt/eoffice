<?php

namespace App\Http\Controllers;

use App\Http\Requests\StoreDepartmentRequest;
use App\Models\Department;
use Illuminate\Http\Request;
use Inertia\Inertia;

class DepartmentController extends Controller
{
    public function index()
    {
        $departments = Department::orderBy('sort_order')->get();

        return Inertia::render('Admin/Departments/Index', [
            'departments' => $departments,
        ]);
    }

    public function store(StoreDepartmentRequest $request)
    {
        Department::create($request->validated());

        if ($request->wantsJson()) {
            return response()->json(['message' => 'Department created successfully.']);
        }

        return redirect()->route('admin.departments.index')
            ->with('message', 'Department created successfully.');
    }

    public function update(Request $request, Department $department)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'code' => ['required', 'string', 'max:50', "unique:departments,code,{$department->id}"],
            'sort_order' => ['required', 'integer', 'min:0'],
            'is_active' => ['required', 'boolean'],
        ]);

        $department->update($validated);

        if ($request->wantsJson()) {
            return response()->json(['message' => 'Department updated successfully.']);
        }

        return redirect()->route('admin.departments.index')
            ->with('message', 'Department updated successfully.');
    }

    public function destroy(Request $request, Department $department)
    {
        $inUse = \App\Models\Document::where('department_id', $department->id)->count();
        $users = \App\Models\User::where('department_id', $department->id)->count();
        $assigned = \Illuminate\Support\Facades\DB::table('admin_department')
            ->where('department_id', $department->id)->count();

        if ($inUse > 0 || $users > 0 || $assigned > 0) {
            return $this->backOrJson(
                $request,
                "Cannot delete “{$department->name}”: {$inUse} document(s), {$users} user account(s), {$assigned} admin assignment(s) still reference it. Deactivate it instead.",
                'error',
                422
            );
        }

        $department->delete();

        if ($request->wantsJson()) {
            return response()->json(['message' => 'Department deleted.']);
        }

        return redirect()->route('admin.departments.index')
            ->with('message', 'Department deleted.');
    }
}
