<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Illuminate\Support\Str;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class User extends Authenticatable
{
    use HasFactory, Notifiable, SoftDeletes;

    // Privileged fields (role/department/is_active) are intentionally NOT
    // mass-assignable — assign them explicitly to prevent escalation.
    protected $fillable = [
        'public_id',
        'name',
        'email',
        'phone',
        'password',
        'two_factor_enabled',
        'last_login_at',
        'last_activity_at',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'last_login_at' => 'datetime',
            'last_activity_at' => 'datetime',
            'is_active' => 'boolean',
            'two_factor_enabled' => 'boolean',
        ];
    }

    protected static function boot(): void
    {
        parent::boot();
        static::creating(function ($user) {
            $user->public_id = (string) Str::uuid();
        });
    }

    public function department(): BelongsTo
    {
        return $this->belongsTo(Department::class);
    }

    /** Departments this admin manages (flexible assignment). Uploaders ignore this. */
    public function assignedDepartments(): BelongsToMany
    {
        return $this->belongsToMany(Department::class, 'admin_department', 'admin_user_id', 'department_id')
            ->withTimestamps();
    }

    public function managesDepartment(int $departmentId): bool
    {
        if (!$this->isAdmin()) {
            return false;
        }
        return $this->assignedDepartments()->where('departments.id', $departmentId)->exists();
    }

    public function documents(): HasMany
    {
        return $this->hasMany(Document::class, 'uploader_id');
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(DocumentReview::class, 'reviewer_id');
    }

    public function notifications(): HasMany
    {
        return $this->hasMany(Notification::class);
    }

    public function auditLogs(): HasMany
    {
        return $this->hasMany(AuditLog::class);
    }

    public function vpnDevices(): HasMany
    {
        return $this->hasMany(VpnDevice::class);
    }

    public function isAdmin(): bool
    {
        return $this->role === 'admin';
    }

    public function isUploader(): bool
    {
        return $this->role === 'uploader';
    }

    /** System admin: manages accounts + department assignments. No review queue. */
    public function isSystemAdmin(): bool
    {
        return $this->role === 'system_admin';
    }
}
