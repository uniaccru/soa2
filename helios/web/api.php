<?php
declare(strict_types=1);

const ROUTES = ['dragon-service' => 24181, 'killer-service' => 24187];
const CA_FILE = __DIR__ . '/server.crt';
const MAX_BODY = 1048576;

function fail(int $status, string $message): never
{
    http_response_code($status);
    header('Content-Type: application/xml; charset=utf-8');
    echo '<?xml version="1.0" encoding="UTF-8"?><error><code>' . $status . '</code><message>'
        . htmlspecialchars($message, ENT_XML1) . '</message></error>';
    exit;
}

$script = $_SERVER['SCRIPT_NAME'];
$rawPath = explode('?', $_SERVER['REQUEST_URI'] ?? '', 2)[0];
if (!str_starts_with($rawPath, $script . '/')) {
    fail(404, 'Not found');
}
$path = substr($rawPath, strlen($script)); 
if (!preg_match('~^/(dragon-service|killer-service)(/\S*)?$~', $path, $match)) {
    fail(404, 'Not found');
}
$port = ROUTES[$match[1]];

$method = $_SERVER['REQUEST_METHOD'];
if (!in_array($method, ['GET', 'POST', 'PUT', 'DELETE', 'HEAD'], true)) {
    fail(405, 'Method not allowed');
}
if (!ini_get('allow_url_fopen')) {
    fail(503, 'allow_url_fopen is disabled in PHP');
}

$body = file_get_contents('php://input', false, null, 0, MAX_BODY + 1);
if ($body === false || strlen($body) > MAX_BODY) {
    fail(413, 'Request body is too large');
}

$headers = ['Accept: ' . ($_SERVER['HTTP_ACCEPT'] ?? 'application/xml'), 'Connection: close',
    'Content-Length: ' . strlen($body)];
if (!empty($_SERVER['CONTENT_TYPE'])) {
    $headers[] = 'Content-Type: ' . $_SERVER['CONTENT_TYPE'];
}

$query = $_SERVER['QUERY_STRING'] ?? '';
$url = 'https://127.0.0.1:' . $port . $path . ($query !== '' ? '?' . $query : '');
$context = stream_context_create([
    'http' => ['method' => $method, 'header' => $headers, 'content' => $body, 'ignore_errors' => true,
        'follow_location' => 0, 'timeout' => 20, 'protocol_version' => 1.1],
    'ssl' => ['verify_peer' => true, 'verify_peer_name' => true, 'peer_name' => 'localhost',
        'cafile' => CA_FILE, 'SNI_enabled' => true, 'SNI_server_name' => 'localhost'],
]);

$stream = @fopen($url, 'rb', false, $context);
if ($stream === false) {
    error_log('api.php: cannot reach ' . $url . ': ' . (error_get_last()['message'] ?? 'unknown'));
    fail(503, 'Service is unavailable');
}
$meta = stream_get_meta_data($stream);
$data = stream_get_contents($stream, 4 * MAX_BODY);
fclose($stream);
if ($data === false) {
    fail(502, 'Bad response from service');
}

http_response_code(502);
foreach ($meta['wrapper_data'] ?? [] as $line) {
    if (preg_match('~^HTTP/\S+ ([0-9]{3})~', $line, $m)) {
        http_response_code((int)$m[1]);
    } elseif (stripos($line, 'Content-Type:') === 0 || stripos($line, 'Location:') === 0) {
        header($line);
    }
}
if ($method !== 'HEAD') {
    echo $data;
}
