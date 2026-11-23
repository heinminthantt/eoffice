declare function route(
    name: string,
    params?: Record<string, unknown> | number | string | Array<string | number>,
    absolute?: boolean,
): string;
