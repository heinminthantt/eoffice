<?php

use App\Http\Controllers\AuthController;
use App\Http\Controllers\DashboardController;
use App\Http\Controllers\DocumentController;
use App\Http\Controllers\AdminDocumentController;
use App\Http\Controllers\AdminUserController;
use App\Http\Controllers\ReviewController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\CategoryController;
use App\Http\Controllers\DepartmentController;
use App\Http\Controllers\FileController;
use App\Http\Controllers\VpnDeviceController;
use Illuminate\Support\Facades\Route;

// Public routes
Route::get('/login', [AuthController::class, 'loginForm'])->name('login');
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:10,1')->name('login.post');

// Password reset via emailed code (no web page — built for the app client).
Route::post('/forgot-password', [AuthController::class, 'forgotPassword'])
    ->middleware('throttle:3,1')->name('password.forgot');
Route::post('/reset-password', [AuthController::class, 'resetPassword'])
    ->middleware('throttle:5,1')->name('password.reset');

// 2FA login step-up (no session yet — challenge carries an opaque token).
Route::post('/2fa/verify', [AuthController::class, 'verifyTwoFactor'])
    ->middleware('throttle:10,1')->name('2fa.verify');

    // Authenticated routes
Route::middleware(['auth'])->group(function () {
    Route::post('/logout', [AuthController::class, 'logout'])->name('logout');

    // Self-service VPN: one-tap own-device setup. The target is always the
    // signed-in user — there is deliberately no {user} parameter here, so
    // this path can never issue a device for someone else.
    Route::post('/vpn/my-device', [VpnDeviceController::class, 'storeSelf'])
        ->middleware('throttle:5,1')->name('vpn.my-device.store');
    Route::get('/vpn/my-device/status', [VpnDeviceController::class, 'statusSelf'])
        ->name('vpn.my-device.status');

    // Self-service security.
    Route::post('/password/change', [AuthController::class, 'changePassword'])->name('password.change');
    Route::post('/2fa/enable', [AuthController::class, 'enableTwoFactor'])->name('2fa.enable');
    Route::post('/2fa/confirm', [AuthController::class, 'confirmTwoFactor'])->name('2fa.confirm');
    Route::post('/2fa/disable', [AuthController::class, 'disableTwoFactor'])->name('2fa.disable');


    // 'dashboard' names the /dashboard route only (route('dashboard') in
    // AuthController resolves to it, as it did when the duplicate name
    // silently resolved to the last registration). '/' is 'home'.
    Route::get('/', [DashboardController::class, 'index'])->name('home');
    Route::get('/dashboard', [DashboardController::class, 'index'])->name('dashboard');

    // Notifications
    Route::get('/notifications', [NotificationController::class, 'index'])->name('notifications.index');
    // read-all MUST register before the {notification} route: 'read-all'
    // otherwise binds as a public_id and markAllAsRead is unreachable.
    Route::post('/notifications/read-all', [NotificationController::class, 'markAllAsRead'])->name('notifications.read-all');
    Route::post('/notifications/{notification:public_id}/read', [NotificationController::class, 'markAsRead'])->name('notifications.read');

    // Documents (Uploader)
    Route::get('/documents', [DocumentController::class, 'index'])->name('documents.index');
    // Must precede /documents/{document:public_id} or "meta" binds as an id.
    Route::get('/documents/meta', [DocumentController::class, 'meta'])->name('documents.meta');
    Route::get('/documents/create', [DocumentController::class, 'create'])->name('documents.create');
    Route::post('/documents', [DocumentController::class, 'store'])->name('documents.store');
    Route::get('/documents/{document:public_id}', [DocumentController::class, 'show'])->name('documents.show');
    Route::get('/documents/{document:public_id}/edit', [DocumentController::class, 'edit'])->name('documents.edit');
    Route::post('/documents/{document:public_id}', [DocumentController::class, 'update'])->name('documents.update');
    Route::post('/documents/{document:public_id}/submit', [DocumentController::class, 'submit'])->name('documents.submit');
    Route::post('/documents/{document:public_id}/version', [DocumentController::class, 'createVersion'])->name('documents.version');
    Route::post('/documents/{document:public_id}/trash', [DocumentController::class, 'trash'])
        ->name('documents.trash')->withTrashed();
    Route::post('/documents/{document:public_id}/restore', [DocumentController::class, 'restore'])
        ->name('documents.restore')->withTrashed();
    Route::delete('/documents/{document:public_id}/force', [DocumentController::class, 'forceDestroy'])
        ->name('documents.forceDelete')->withTrashed();

    // Admin routes
    Route::middleware(['can:access-admin'])->prefix('admin')->name('admin.')->group(function () {
        Route::get('/inbox', [AdminDocumentController::class, 'inbox'])->name('inbox');
        Route::get('/documents/{document:public_id}/review', [AdminDocumentController::class, 'review'])->name('documents.review');
        Route::post('/documents/{document:public_id}/review', [ReviewController::class, 'store'])->name('reviews.store');

        Route::get('/categories', [CategoryController::class, 'index'])->name('categories.index');
        Route::post('/categories', [CategoryController::class, 'store'])->name('categories.store');
        Route::post('/categories/{category}', [CategoryController::class, 'update'])->name('categories.update');
        Route::delete('/categories/{category}', [CategoryController::class, 'destroy'])->name('categories.destroy');

        // Admin → department(s) FYI broadcast.
        Route::post('/broadcast', [AdminDocumentController::class, 'broadcast'])->name('documents.broadcast');
    });

    // System administration: accounts + departments + department assignments.
    // Separate gate — reviewers never see these, sysadmins never review.
    Route::middleware(['can:access-system'])->prefix('admin')->name('admin.')->group(function () {
        Route::get('/departments', [DepartmentController::class, 'index'])->name('departments.index');
        Route::post('/departments', [DepartmentController::class, 'store'])->name('departments.store');
        Route::post('/departments/{department}', [DepartmentController::class, 'update'])->name('departments.update');
        Route::delete('/departments/{department}', [DepartmentController::class, 'destroy'])->name('departments.destroy');

        Route::get('/assignments', [AdminDocumentController::class, 'assignments'])->name('assignments.index');
        Route::post('/admins/{admin}/departments', [AdminDocumentController::class, 'syncAssignments'])->name('assignments.sync');

        Route::get('/users', [AdminUserController::class, 'index'])->name('users.index');
        Route::post('/users', [AdminUserController::class, 'store'])->name('users.store');
        Route::post('/users/{user}', [AdminUserController::class, 'update'])->name('users.update');
        Route::post('/users/{user}/toggle-active', [AdminUserController::class, 'toggleActive'])->name('users.toggle-active');

        // One-click VPN keys (system_admin only, throttled, audited; private shown once).
        Route::get('/users/{user}/vpn-devices', [VpnDeviceController::class, 'index'])->name('vpn.index');
        Route::post('/users/{user}/vpn-devices', [VpnDeviceController::class, 'store'])
            ->middleware('throttle:5,1')->name('vpn.store');
        Route::delete('/vpn-devices/{vpnDevice}', [VpnDeviceController::class, 'destroy'])
            ->middleware('throttle:10,1')->name('vpn.destroy');
    });

    // File access (authorized streaming)
    Route::get('/documents/{document:public_id}/versions/{version}/view', [FileController::class, 'viewOriginal'])
        ->name('files.view-original');
    Route::get('/documents/{document:public_id}/reviewed/view', [FileController::class, 'viewReviewed'])
        ->name('files.view-reviewed');

    // API routes for annotations
    Route::get('/api/documents/{document:public_id}/annotations', [ReviewController::class, 'annotations'])
        ->name('api.annotations');
});
