export default {
  async fetch(request, env) {
    const response = await env.ASSETS.fetch(request);
    if (response.status !== 404) return response;
    const missing = new Response(response.body, response);
    missing.headers.set('Cache-Control', 'no-store');
    return missing;
  },
};
