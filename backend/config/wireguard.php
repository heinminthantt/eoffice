<?php

return [
    'server_pubkey' => env('WG_SERVER_PUBKEY', ''),
    'endpoint' => env('WG_ENDPOINT', 'YOUR_PUBLIC_IP:51820'),
    'subnet' => env('WG_SUBNET', '10.50.0.0/24'),
    'server_address' => env('WG_SERVER_ADDRESS', '10.50.0.1'),
    // DNS handed to clients; defaults to the server address, as before.
    'dns' => env('WG_DNS', env('WG_SERVER_ADDRESS', '10.50.0.1')),
];
