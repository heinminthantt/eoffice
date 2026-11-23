<?php

namespace App\Http\Controllers;

use App\Models\Department;
use App\Models\User;
use App\Models\VpnDevice;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Inertia\Inertia;

class AdminUserController extends Controller
{
    public function index(Request $request)
    {
        $q = User::with(['department:id,name,code', 'assignedDepartments:id,name,code'])
            ->orderBy('role')->orderBy('name');

        // Search across name/email/phone (escaped LIKE, same pattern as documents).
        if ($s = trim((string) $request->query('search', ''))) {
            $like = '%'.str_replace(['\\', '%', '_'], ['\\\\', '\\%', '\\_'], $s).'%';
            $q->where(fn ($w) => $w->where('name', 'like', $like)
                ->orWhere('email', 'like', $like)->orWhere('phone', 'like', $like));
        }
        if ($request->filled('role')) {
            $q->where('role', $request->query('role'));
        }
        if ($request->filled('is_active')) {
            $q->where('is_active', filter_var($request->query('is_active'), FILTER_VALIDATE_BOOLEAN));
        }
        if ($request->filled('department_id')) {
            $q->where('department_id', (int) $request->query('department_id'));
        }

        $departments = $this->departmentsWithHolders();

        // Both branches paginate (20/page) and both carry the departments +
        // holder data: the Flutter users screen needs `departments[].holder`
        // for its conflict badges whichever envelope it receives. (The JSON
        // branch previously returned a bare paginator with no departments,
        // so the conflict UI silently rendered empty over JSON.)
        $users = $q->paginate(20, ['id', 'public_id', 'name', 'email', 'phone', 'role', 'department_id', 'is_active'])
            ->appends($request->query());

        if ($request->wantsJson()) {
            $this->attachVpnActive($users->getCollection());
            return response()->json(array_merge($users->toArray(), [
                'departments' => $departments,
            ]));
        }

        $this->attachVpnActive($users->getCollection());
        return Inertia::render('Admin/Users/Index', [
            'users' => $users,
            'departments' => $departments,
        ]);
    }

    /**
     * Active departments with their exclusive holder (one admin per
     * department) so the client can badge conflicts and offer hand-overs
     * without extra round-trips.
     */
    private function departmentsWithHolders()
    {
        $departments = Department::where('is_active', true)->orderBy('sort_order')->get(['id', 'name', 'code']);
        $holders = \Illuminate\Support\Facades\DB::table('admin_department')
            ->join('users', 'users.id', '=', 'admin_department.admin_user_id')
            ->whereIn('admin_department.department_id', $departments->pluck('id'))
            ->select('admin_department.department_id', 'users.id as admin_id', 'users.name as admin_name')
            ->get()
            ->keyBy('department_id');
        $departments->each(fn ($d) => $d->setAttribute('holder', $holders->get($d->id)));

        return $departments;
    }

    /**
     * One boolean the non-tech admin UI needs: does this person currently
     * have VPN access? Deliberately NOT the device list — no keys or IPs
     * are attached here; the users screen only shows "can connect".
     */
    private function attachVpnActive($users): void
    {
        if ($users->isEmpty()) {
            return;
        }
        $activeIds = VpnDevice::whereIn('user_id', $users->pluck('id'))
            ->whereNull('revoked_at')->pluck('user_id')->unique();
        $users->each(fn ($u) => $u->setAttribute('vpn_active', $activeIds->contains($u->id)));
    }

    public function store(Request $request)
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            // Accounts are created by a system admin here (admins included):
            // stronger policy than self-service (min 12, mixed case, numbers).
            'password' => ['required', 'string', 'max:72',
                \Illuminate\Validation\Rules\Password::min(12)->mixedCase()->numbers()],
            'role' => ['required', 'in:admin,uploader,system_admin'],
            'department_id' => ['nullable', 'integer', 'exists:departments,id'],
            'department_ids' => ['nullable', 'array'],
            'department_ids.*' => ['integer', 'exists:departments,id'],
        ]);

        if ($data['role'] === 'uploader' && empty($data['department_id'])) {
            return $this->backOrJson($request, 'Uploaders need a home department.', 'department_id', 422);
        }

        // Exclusive assignment holds at creation too.
        if ($data['role'] === 'admin' && !empty($data['department_ids'])) {
            $conflict = $this->heldDepartments($data['department_ids'], null);
            if ($conflict) {
                return $this->backOrJson($request, $conflict, 'department_ids', 422);
            }
        }

        $user = User::forceCreate([
            'name' => $data['name'],
            'email' => $data['email'],
            'password' => Hash::make($data['password']),
            'role' => $data['role'],
            'department_id' => $data['role'] === 'uploader' ? $data['department_id'] : null,
            'is_active' => true,
        ]);

        if ($data['role'] === 'admin') {
            $user->assignedDepartments()->sync($data['department_ids'] ?? []);
        }

        return redirect()->route('admin.users.index')->with('message', "{$user->name} created.");
    }

    /** Activate/deactivate. Never yourself — that would lock you out mid-session. */
    public function toggleActive(Request $request, User $user)
    {
        if ($user->id === $request->user()->id) {
            return $this->backOrJson($request, 'You cannot deactivate your own account.', 'error', 422);
        }

        $user->update(['is_active' => !$user->is_active]);

        $state = $user->is_active ? 'activated' : 'deactivated';
        return $this->backOrJson($request, "{$user->name} {$state}.");
    }

    /**
     * Edit one account: name, email, phone, password reset, and for
     * uploaders the home department. Role changes are deliberately out —
     * create the right account type instead of morphing one.
     */
    public function update(Request $request, User $user)
    {
        $data = $request->validate([
            'name' => ['sometimes', 'string', 'max:255'],
            'email' => ['sometimes', 'email', 'max:255', "unique:users,email,{$user->id}"],
            'phone' => ['sometimes', 'nullable', 'string', 'regex:/^\+[1-9]\d{7,14}$/', "unique:users,phone,{$user->id}"],
            'password' => ['sometimes', 'nullable', 'string', 'max:72',
                \Illuminate\Validation\Rules\Password::min(12)->mixedCase()->numbers()],
            'department_id' => ['sometimes', 'nullable', 'integer', 'exists:departments,id'],
        ]);

        if (array_key_exists('department_id', $data)) {
            if (!$user->isUploader()) {
                return $this->backOrJson($request, 'Only uploaders have a home department.', 'department_id', 422);
            }
            if (empty($data['department_id'])) {
                return $this->backOrJson($request, 'Uploaders need a home department.', 'department_id', 422);
            }
        }

        $patch = array_filter($data, fn ($v, $k) => $k !== 'password' || !empty($v), ARRAY_FILTER_USE_BOTH);
        if (isset($patch['password'])) {
            $patch['password'] = Hash::make($patch['password']);
        }
        if ($patch) {
            $user->update($patch);
        }

        \App\Services\AuditLogService::log('ACCOUNT_UPDATED', $request->user()?->id, null, null, [
            'account_id' => $user->id, 'fields' => array_keys($patch),
        ]);

        return $this->backOrJson($request, "{$user->name} updated.");
    }

    /**
     * "Dept X (held by Y)" message shared by create + sync. $exceptAdminId
     * lets an admin keep their own departments while editing.
     */
    private function heldDepartments(array $departmentIds, ?int $exceptAdminId): ?string
    {
        $held = Department::whereIn('id', $departmentIds)
            ->whereHas('admins', fn ($q) => $exceptAdminId
                ? $q->where('users.id', '!=', $exceptAdminId)
                : $q->whereRaw('1 = 1'))
            ->with(['admins:id,name'])
            ->get()
            ->map(function ($d) use ($exceptAdminId) {
                $holder = $exceptAdminId
                    ? $d->admins->firstWhere('id', '!=', $exceptAdminId)?->name
                    : $d->admins->first()?->name;
                return "{$d->name} (held by {$holder})";
            });

        return $held->isNotEmpty()
            ? 'Already assigned: '.$held->join(', ').'. Unassign them first or hand them over.'
            : null;
    }
}
