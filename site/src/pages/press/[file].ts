import type { APIRoute, GetStaticPaths } from 'astro';
import { pressFiles } from '../../lib/press';

export const getStaticPaths: GetStaticPaths = () => [...pressFiles.keys()].map((file) => ({ params: { file } }));

export const GET: APIRoute = ({ params }) => new Response(new Uint8Array(pressFiles.get(params.file!)!));
