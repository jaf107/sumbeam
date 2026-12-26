/** What every function does the same way: answering, and letting only our own web app ask from a browser. */

export const json = (body: unknown, status = 200) => Response.json(body, { status });

/** Adds what a browser needs to see before it hands our answer to the web app. Any other site gets nothing. */
export async function fromOurApp(req: Request, origins: string[], answer: () => Promise<Response>): Promise<Response> {
  const origin = req.headers.get('origin');
  const isOurs = origin !== null && origins.includes(origin);
  const headers: Record<string, string> = {
    vary: 'origin',
    ...(isOurs && { 'access-control-allow-origin': origin }),
  };
  if (req.method === 'OPTIONS') {
    if (isOurs) {
      headers['access-control-allow-methods'] = 'GET, POST';
      headers['access-control-allow-headers'] = 'authorization, apikey, content-type';
      headers['access-control-max-age'] = '86400';
    }
    return new Response(null, { status: 204, headers });
  }
  const res = await answer();
  const all = new Headers(res.headers);
  for (const [name, value] of Object.entries(headers)) all.set(name, value);
  all.set('cache-control', 'no-store'); // answers hold a person's messages and keys
  return new Response(res.body, { status: res.status, headers: all });
}
