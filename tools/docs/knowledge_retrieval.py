#!/usr/bin/env python3
"""Local source-bound reference retriever/agent context adapter; no model or network.

The unchanged retrieval_eval.py remains the lexical baseline. This proposed
method adds explicit heading/title fields, document diversity, and one bounded
route to a linked primary owner-intent record. All returned text is rehydrated
from current permitted source, including when a persisted snapshot is supplied.
"""
from __future__ import annotations
import argparse
from collections import Counter
from datetime import date
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
from urllib.parse import unquote, urlsplit

try:
    from . import retrieval_eval as baseline
    from .retrieval_policy import POLICY_VERSION, HISTORICAL_AUTHORITY, frontmatter_field, require_authority
except ImportError:
    import retrieval_eval as baseline
    from retrieval_policy import POLICY_VERSION, HISTORICAL_AUTHORITY, frontmatter_field, require_authority

METHOD = 'source-bound-field-bm25-post976-v1'
REQUIRED = {'title', 'status', 'document-kind', 'scope', 'canonical-for', 'last-reviewed', 'related-documents'}
LINKS = re.compile(r'\[[^\]]+\]\(([^\s)]+)(?:\s+[^)]*)?\)')
MAX_SOURCE_BYTES = 1_000_000


def scalar(value: str) -> str:
    if not isinstance(value, str):
        raise ValueError('Unsupported metadata scalar')
    value = value.strip()
    return value[1:-1] if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'" else value


def source_frontmatter(path: Path) -> dict:
    """Stricter adapter intake using the existing authority-key grammar.

    The baseline evaluator and policy stay unchanged. This adapter additionally
    rejects ambiguous status/selection fields before indexing or following text.
    """
    text = path.read_text(encoding='utf-8-sig').replace('\r\n', '\n')
    if not text.startswith('---\n'):
        return {}
    lines = text.splitlines()
    try:
        end = lines.index('---', 1)
    except ValueError as exc:
        raise ValueError('Unterminated frontmatter') from exc
    result, previous = {}, None
    for line in lines[1:end]:
        if line[:1].isspace() and line.strip().startswith('- '):
            if previous not in {'canonical-for', 'related-documents'} or result.get(previous) != '':
                raise ValueError('Unsupported list continuation after scalar frontmatter')
            continue
        field = frontmatter_field(line)
        if field is not None:
            key, value = field
            if key in result:
                raise ValueError('Duplicate frontmatter ' + key)
            result[key], previous = value, key
    return result


def git_identity(root: Path, paths: list[str]) -> dict:
    """Bind clean bytes to local immutable Git objects; never fetch missing data."""
    command = ['git', '--no-lazy-fetch', '--literal-pathspecs', '-C', str(root)]
    env = os.environ | {'GIT_NO_LAZY_FETCH': '1'}
    probe = subprocess.run(command + ['rev-parse', '--show-toplevel', 'HEAD', 'HEAD^{tree}'],
                           capture_output=True, text=True, env=env, timeout=15)
    lines = probe.stdout.strip().splitlines()
    if probe.returncode or len(lines) != 3 or Path(lines[0]).resolve() != root:
        return {'status': 'unversioned-or-unavailable', 'head': None, 'tree': None, 'blobs': {}}
    paths = sorted(set(paths))
    if any('\n' in path or '\r' in path or '\0' in path for path in paths):
        raise ValueError('Unsupported source path in immutable identity batch')
    # stdin avoids Windows command-line limits for large current corpora and
    # never recursively expands a linked directory into an evidence archive.
    requests = ''.join(lines[1] + ':' + path + '\n' for path in paths).encode()
    result = subprocess.run(command + ['cat-file', '--batch-check'], input=requests,
                            capture_output=True, env=env, timeout=30)
    if result.returncode:
        raise ValueError('Source Git tree unavailable locally; prepare objects explicitly')
    blobs = {}
    records = result.stdout.decode().splitlines()
    if len(records) != len(paths):
        raise ValueError('Incomplete immutable source identity batch')
    for path, record in zip(paths, records):
        parts = record.split()
        if len(parts) == 3 and parts[1] == 'blob':
            blobs[path] = parts[0]
        elif record.endswith(' missing') or (len(parts) == 3 and parts[1] == 'tree'):
            continue
        else:
            raise ValueError('Unexpected immutable source identity record')
    return {'status': 'local-objects-only', 'head': lines[1], 'tree': lines[2], 'blobs': blobs}


def source_identity(path: Path, root: Path, data: bytes, revision: dict) -> dict:
    relative = path.relative_to(root).as_posix()
    committed = revision['blobs'].get(relative)
    algorithm = hashlib.sha256 if committed and len(committed) == 64 else hashlib.sha1
    actual = algorithm(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
    matches = committed is not None and actual == committed
    return {'path': relative, 'sha256': digest(data), 'bytes': len(data),
            'git_blob': committed, 'matches_commit': matches,
            'immutable_ref': revision['head'] + ':' + relative if matches else None,
            'source_state': 'committed-bytes' if matches else 'working-tree-only'}


def file_source_identity(path: Path, root: Path, revision: dict) -> dict:
    """Fingerprint linked files without a suffix allowlist or large allocation."""
    relative = path.relative_to(root).as_posix()
    committed = revision['blobs'].get(relative)
    size = path.stat().st_size
    content = hashlib.sha256()
    blob = hashlib.sha256() if committed and len(committed) == 64 else hashlib.sha1()
    blob.update(b'blob ' + str(size).encode() + b'\0')
    read = 0
    with path.open('rb') as stream:
        while block := stream.read(1024 * 1024):
            content.update(block)
            blob.update(block)
            read += len(block)
    if read != size or path.stat().st_size != size:
        raise ValueError('Source changed while fingerprinting: ' + relative)
    matches = committed is not None and blob.hexdigest() == committed
    return {'path': relative, 'sha256': content.hexdigest(), 'bytes': read,
            'git_blob': committed, 'matches_commit': matches,
            'immutable_ref': revision['head'] + ':' + relative if matches else None,
            'source_state': 'committed-bytes' if matches else 'working-tree-only'}


def claim_scope(metadata: dict, historical: bool) -> str:
    if historical:
        return 'Dated historical evidence; no current instructions, implementation or approval.'
    if scalar(metadata.get('authority', '')) == 'owner-confirmed-intent':
        return 'Owner direction within its stated scope; implementation is not established by retrieval.'
    if scalar(metadata.get('document-kind', '')) in {'evidence', 'research'}:
        return 'Source-specific research/evidence; no general functionality or owner acceptance inferred.'
    if scalar(metadata.get('status', '')) != 'Current':
        return 'Stated design or planning status; no implementation or runtime acceptance inferred.'
    return 'Current documentation claim; inspect executable source for present behavior and dated evidence for runtime results.'


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def canonical_json(value) -> bytes:
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=False).encode()


def no_duplicate_pairs(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError('Duplicate JSON key: '+key)
        result[key] = value
    return result


def read_json(path: Path):
    return json.loads(path.read_text(encoding='utf-8-sig'), object_pairs_hook=no_duplicate_pairs)


def relative_path(path: Path, root: Path) -> str:
    return path.relative_to(root/'docs').as_posix() if path.is_relative_to(root/'docs') else '../'+path.name


def local_links(path: Path, root: Path) -> list[str]:
    """Retain missing local routes explicitly, without opening their contents."""
    result = set()
    for target in LINKS.findall(path.read_text(encoding='utf-8-sig')):
        url = urlsplit(target)
        if url.scheme or url.netloc or not url.path:
            continue
        candidate = (path.parent/unquote(url.path)).resolve()
        if candidate.is_relative_to(root) and '.git' not in candidate.relative_to(root).parts:
            result.add(candidate.relative_to(root).as_posix())
    return sorted(result)


def validate_current_metadata(path: Path) -> dict:
    metadata = source_frontmatter(path)
    missing = REQUIRED-set(metadata)
    if missing:
        raise ValueError('Incomplete current-source metadata: '+str(path)+'; '+', '.join(sorted(missing)))
    date.fromisoformat(scalar(metadata['last-reviewed']))
    if any(not scalar(metadata[key]) for key in ('title','status','document-kind','scope')):
        raise ValueError('Empty current-source metadata: '+str(path))
    if scalar(metadata['status']) not in {'Current', 'Approved', 'Approved design', 'Planned', 'Deferred', 'Rejected', 'Ambiguous'}:
        raise ValueError('Authority boundary: unsupported or historical current-document status')
    if scalar(metadata['document-kind']) not in {'contract', 'design', 'decision', 'guide', 'runbook', 'reference', 'evidence', 'research'}:
        raise ValueError('Unsupported current answer document-kind')
    if scalar(metadata.get('retrieval', 'default')) != 'default':
        raise ValueError('Explicit-only document cannot be admitted through the current adapter')
    return metadata


def source_snapshot(root: Path, historical: bool, max_words: int, *, include_chunks=True) -> tuple[dict, list[dict]]:
    root = root.resolve()
    manifest = root/'docs'/('history/engineering/retrieval-corpus.json' if historical else 'reference/retrieval-corpus.json')
    if manifest.is_file():
        declared = read_json(manifest)
        if not isinstance(declared, dict) or not isinstance(declared.get('documents'), list) or not declared['documents']:
            raise ValueError('Corpus manifest needs a nonempty documents array')
    paths = baseline.selected_paths(root, historical=historical)
    links = {path: local_links(path, root) for path in paths}
    source_paths = sorted({target for targets in links.values() for target in targets
                           if historical or not target.startswith(('docs/history/', 'docs/audits/'))})
    revision = git_identity(root, [p.relative_to(root).as_posix() for p in paths] + source_paths)
    chunks, documents = [], []
    for path in paths:
        metadata = source_frontmatter(path) if historical else validate_current_metadata(path)
        require_authority(path, root, historical=historical, metadata=metadata)
        data = path.read_bytes()
        doc_sha = digest(data)
        authority = HISTORICAL_AUTHORITY if historical else scalar(metadata.get('authority','current-documentation'))
        bound = source_identity(path, root, data, revision)
        documents.append({**bound,
                          'authority': authority, 'status': scalar(metadata.get('status','unlabelled')),
                          'document_kind': scalar(metadata.get('document-kind','unlabelled')),
                          'links': links[path]})
        if include_chunks:
            for chunk in baseline.chunk_document(path, root, max_words, historical=historical):
                # v1 policy labels owner intent as current documentation. Keep
                # its permitted selection but retain the source's narrower class.
                text = chunk['text'].replace('authority: current-documentation\n', 'authority: '+authority+'\n', 1)
                text = 'Claim scope: ' + claim_scope(metadata, historical) + '\n' + text
                chunk = {**chunk, 'text': text, 'authority': authority}
                chunk = {**chunk, 'source_sha256': doc_sha, 'context_sha256': digest(chunk['text'].encode()),
                         'status': scalar(metadata.get('status','unlabelled')),
                         'document_kind': scalar(metadata.get('document-kind','unlabelled')),
                         'claim_scope': claim_scope(metadata, historical),
                         'source_reference': bound}
                chunk['id'] = digest(canonical_json([chunk['path'],chunk['heading'],chunk['part'],chunk['context_sha256']]))
                chunks.append(chunk)
            if path.read_bytes() != data:
                raise ValueError('Source changed during snapshot construction: '+str(path))
    if not documents or (include_chunks and not chunks):
        raise ValueError('No permitted source contexts')
    helpers = {p.name:digest(p.read_bytes()) for p in (Path(__file__), Path(baseline.__file__), Path(baseline.__file__).with_name('retrieval_policy.py'))}
    # Track linked executable/configuration source independently of prose. A
    # changed lock/API/script invalidates an old agent context even if a manual
    # has not yet been updated. History and images are not auto-ingested.
    source_inputs=[]
    for target in source_paths:
        source=root/target
        if not source.is_file():
            source_inputs.append({'path': target, 'available': False,
                                  'reason': 'directory-navigation' if source.is_dir() else 'missing-local-source'})
        else:
            # Hash large linked sources too: the context byte cap must not
            # permit an equal-size code change to reuse old document contexts.
            source_inputs.append({'available': True, 'context_available':source.stat().st_size <= MAX_SOURCE_BYTES,
                                  **file_source_identity(source, root, revision)})
    identity = {'schema':1, 'method':METHOD, 'policy':POLICY_VERSION, 'historical':historical, 'max_words':max_words,
                'manifest_sha256':digest(manifest.read_bytes()) if manifest.is_file() else None,
                'helpers':helpers,'documents':documents,'linked_source_inputs':source_inputs,
                'source_revision': {key: value for key, value in revision.items() if key != 'blobs'}}
    identity['source_fingerprint'] = digest(canonical_json(identity))
    return identity, chunks


def validate_cache_path(root: Path, cache: Path) -> None:
    """Derived snapshots may never replace repository source or Git metadata."""
    resolved = cache.resolve()
    if resolved.is_relative_to(root.resolve()):
        raise ValueError('Cache must be outside the source repository')
    for directory in (resolved, *resolved.parents):
        if directory.name == '.git' or (directory/'.git').exists() or ((directory/'HEAD').is_file() and (directory/'objects').is_dir() and (directory/'refs').is_dir()):
            raise ValueError('Cache must be outside every Git worktree and metadata directory')


def validate_output_path(root: Path, output: Path, *inputs: Path) -> None:
    """Reports cannot overwrite source, a sealed fixture or a symlink alias."""
    try:
        validate_cache_path(root, output)
    except ValueError as exc:
        raise ValueError(str(exc).replace('Cache', 'Output')) from exc
    resolved = output.resolve()
    for source in inputs:
        if resolved == source.resolve() or (output.exists() and source.exists() and output.samefile(source)):
            raise ValueError('Output collides with a protected input: ' + str(source))
    if output.is_file() and output.stat().st_nlink > 1:
        raise ValueError('Output has multiple hard links; use a new report path')


def load_snapshot(root: Path, historical=False, max_words=420, cache: Path | None=None):
    """Validate persisted snapshots against fresh source; remove obsolete contexts.

    This small corpus favors full freshness verification over trusting a stale
    vector store. The snapshot supports custody/reuse, not a promised speedup.
    No cache can supply text, selection or authority independently of source.
    """
    if cache is not None:
        validate_cache_path(root, cache)
    identity, chunks = source_snapshot(root, historical, max_words)
    state = 'not-requested'
    if cache is not None:
        state = 'created'
        if cache.exists():
            try:
                saved = read_json(cache)
                if saved['identity'] == identity and saved['chunks'] == chunks and saved['payload_sha256'] == digest(canonical_json([identity,chunks])):
                    state = 'validated-current'
                else:
                    state = 'rebuilt-stale-or-corrupt'
            except (OSError, ValueError, KeyError, TypeError):
                state = 'rebuilt-stale-or-corrupt'
        if state != 'validated-current':
            cache.parent.mkdir(parents=True, exist_ok=True)
            payload = {'identity':identity,'chunks':chunks,'payload_sha256':digest(canonical_json([identity,chunks]))}
            name = None
            try:
                with tempfile.NamedTemporaryFile(mode='w',encoding='utf-8',dir=cache.parent,prefix='.'+cache.name+'.',delete=False) as staged:
                    name = staged.name
                    json.dump(payload, staged, ensure_ascii=False, separators=(',',':'))
                    staged.flush()
                os.replace(name,cache)
                name = None
            finally:
                if name is not None:
                    Path(name).unlink(missing_ok=True)
    return identity,chunks,state


class Retriever:
    def __init__(self, root: Path, *, historical=False, max_words=420, cache: Path | None=None):
        if max_words < 1:
            raise ValueError('max_words must be positive')
        start = time.perf_counter()
        self.root = root.resolve()
        self.identity,self.chunks,self.cache_state = load_snapshot(self.root,historical,max_words,cache)
        # The added safety scope is shown to consumers, but must not create
        # lexical matches or inflate scores for generic warning vocabulary.
        self.counts = [Counter(baseline.tokens(chunk['text'].partition('\n')[2])) for chunk in self.chunks]
        self.lengths = [sum(c.values()) for c in self.counts]
        self.mean = sum(self.lengths)/len(self.lengths)
        self.df = Counter(term for count in self.counts for term in count)
        self.heading_terms = [set(baseline.tokens(c['heading'])) for c in self.chunks]
        self.title_terms = [set(baseline.tokens(c['title'])) for c in self.chunks]
        self.documents = {relative_path(self.root/d['path'],self.root):d for d in self.identity['documents']}
        self.startup_seconds = time.perf_counter()-start

    def query(self, query: str, k=5) -> dict:
        if k < 1:
            raise ValueError('k must be positive')
        started = time.perf_counter()
        current,_=source_snapshot(self.root,self.identity['historical'],self.identity['max_words'],include_chunks=False)
        if current != self.identity:
            raise ValueError('Stale retriever instance: source changed; rebuild before querying')
        words = sorted(set(baseline.tokens(query)))
        scores=[]
        n=len(self.chunks)
        for index,count in enumerate(self.counts):
            score=0.0
            field_bonus=0.0
            matched=0
            for word in words:
                if not count[word]:
                    continue
                matched+=1
                idf=math.log(1+(n-self.df[word]+.5)/(self.df[word]+.5))
                freq=count[word]
                score += idf*freq*2.2/(freq+1.2*(.25+.75*self.lengths[index]/self.mean))
                field_bonus += idf*(.7*(word in self.heading_terms[index])+.2*(word in self.title_terms[index]))
            # The BM25 text already contains these fields. Bound their extra
            # influence by query coverage: one ambiguous heading word must not
            # receive the full bonus for a longer, more specific question.
            score += field_bonus*matched/max(1,len(words))
            scores.append(score)
        ordered=sorted(range(n),key=lambda i:(-scores[i],self.chunks[i]['path'],self.chunks[i]['heading'],self.chunks[i]['part']))
        chosen=[]
        seen=set()
        for index in ordered:
            path=self.chunks[index]['path']
            if scores[index] > 0 and path not in seen:
                chosen.append(index);seen.add(path)
            if len(chosen)==k:
                break
        route=None
        # Follow only a declared, selected current primary-intent source from
        # the best document. No archive, audit, fixture target or path lookup.
        if chosen and k > 1 and not self.identity['historical']:
            first=self.chunks[chosen[0]]['path']
            links=set(self.documents[first]['links'])
            primary=next((i for i in ordered if scores[i] > 0 and self.chunks[i]['authority']=='owner-confirmed-intent'
                          and self.documents[self.chunks[i]['path']]['path'] in links),None)
            if primary is not None and self.chunks[primary]['path'] not in seen:
                chosen.insert(1,primary);chosen=chosen[:k]
                route={'from':first,'to':self.chunks[primary]['path'],'reason':'linked-primary-owner-intent','one_hop':True}
        hits=[{'rank':rank+1,'score':round(scores[index],6),**self.chunks[index]} for rank,index in enumerate(chosen)]
        routes=[]
        for hit in hits:
            for target in self.documents[hit['path']]['links']:
                historical_target = target.startswith(('docs/history/','docs/audits/'))
                routes.append({'from':hit['path'],'target':target,'authority':'historical-non-authoritative' if historical_target else 'inspect-source',
                               'automatic_ingestion':False,'requires_explicit_history':historical_target,
                               'available':(self.root/target).is_file(),
                               'availability':'file' if (self.root/target).is_file() else 'directory-navigation' if (self.root/target).is_dir() else 'missing-local-source'})
        return {'method':METHOD,'query':query,'source_fingerprint':self.identity['source_fingerprint'],
                'historical_opt_in':self.identity['historical'],'cache_state':self.cache_state,
                'answer_scope':'Retrieved source contexts only; no generative answer or implementation authorization.',
                'source_precedence':'Present executable/configuration source governs behavior. Documentation, research and historical assertions require separate verification.',
                'score_scope':'Lexical ranking only; scores are not probabilities or factual confidence.',
                'unavailable_sources':[route for route in routes if not route['available']],
                'abstention':not hits,'primary_route':route,'hits':hits,'source_routes':routes,
                'elapsed_seconds':time.perf_counter()-started}

    def read_source(self, result: dict, target: str) -> dict:
        """Agent's explicit second step: follow one current in-repository source.

        Historical routes are never followed by current mode. A model is not
        executed. The caller receives source identity and must interpret it.
        """
        # Refresh current selection and bytes before accepting a cached result.
        current,_=source_snapshot(self.root,self.identity['historical'],self.identity['max_words'],include_chunks=False)
        if current['source_fingerprint'] != self.identity['source_fingerprint'] or result.get('source_fingerprint') != self.identity['source_fingerprint']:
            raise ValueError('Stale context: rebuild and retrieve again before following source')
        allowed={route['target']:route for route in result.get('source_routes',[])}
        # Recompute allowed links from actual returned contexts, not caller data.
        admitted_ids={chunk['id']:chunk for chunk in self.chunks}
        actual_targets=set()
        for hit in result.get('hits',[]):
            expected=admitted_ids.get(hit.get('id'))
            if expected is None or any(hit.get(k)!=expected[k] for k in expected):
                raise ValueError('Altered context cannot authorize source access')
            actual_targets.update(self.documents[hit['path']]['links'])
        if target not in allowed or target not in actual_targets:
            raise ValueError('Source was not linked from the supplied verified contexts')
        path=(self.root/target).resolve()
        if not path.is_relative_to(self.root):
            raise ValueError('Source route left repository')
        if not path.is_file():
            raise ValueError('Source unavailable locally: '+target)
        is_history=path.relative_to(self.root).as_posix().startswith(('docs/history/','docs/audits/'))
        if is_history and not self.identity['historical']:
            raise ValueError('Historical source requires explicit historical retrieval')
        if path.suffix=='.md' and not is_history:
            selected={d['path'] for d in self.identity['documents']}
            if path.relative_to(self.root).as_posix() not in selected:
                raise ValueError('Linked Markdown is not an admitted answer document; use navigation manually')
            require_authority(path, self.root, historical=False, metadata=validate_current_metadata(path))
        data=path.read_bytes()
        if len(data)>MAX_SOURCE_BYTES:
            raise ValueError('Source too large for bounded context; inspect explicitly outside adapter')
        expected_inputs = {row['path']:row for row in self.identity['linked_source_inputs'] + self.identity['documents']}
        if target in expected_inputs and expected_inputs[target].get('sha256') != digest(data):
            raise ValueError('Stale source route; rebuild before reading')
        return {'path':target,'sha256':digest(data),'bytes':len(data),'source_reference':expected_inputs.get(target),
                'authority':HISTORICAL_AUTHORITY if is_history else 'source-inspection-not-acceptance',
                'text':data.decode('utf-8'),'permission':'Reading this source grants no execution permission'}


def evaluate(retriever: Retriever, fixture: Path, output: Path, k=5, contexts=False) -> dict:
    validate_output_path(retriever.root, output, fixture)
    questions=read_json(fixture)['questions'];rows=[]
    if not questions or len({q['id'] for q in questions}) != len(questions):
        raise ValueError('Questions must be nonempty and uniquely identified')
    for question in questions:
        result=retriever.query(question['query'],k)
        rank=next((h['rank'] for h in result['hits'] if h['path'] in question['canonical']),None)
        row={**question,'canonical_rank':rank,**{key:result[key] for key in ('primary_route','elapsed_seconds','abstention')}}
        row['hits']=result['hits'] if contexts else [{key:hit[key] for key in ('rank','score','id','path','heading','part','authority','status','document_kind','source_sha256','context_sha256')} for hit in result['hits']]
        rows.append(row)
    summary={'questions':len(rows),'canonical_hit_at_1':sum(r['canonical_rank']==1 for r in rows),
             'canonical_hit_at_3':sum(r['canonical_rank'] is not None and r['canonical_rank']<=3 for r in rows),
             'canonical_hit_at_5':sum(r['canonical_rank'] is not None and r['canonical_rank']<=5 for r in rows),
             'canonical_hit_at_k':sum(r['canonical_rank'] is not None for r in rows),
             'mrr_at_k':round(sum(1/r['canonical_rank'] if r['canonical_rank'] else 0 for r in rows)/len(rows),4),
             'historical_authority_violations':sum(h['authority'] != HISTORICAL_AUTHORITY if retriever.identity['historical'] else h['authority']==HISTORICAL_AUTHORITY for r in rows for h in r['hits']),
             'answer_sufficiency':'Not inferred from canonical recall; independent source/context review required.',
             'mean_query_ms':round(1000*sum(r['elapsed_seconds'] for r in rows)/len(rows),3)}
    report={'method':METHOD,'historical_opt_in':retriever.identity['historical'],'k':k,'fixture_sha256':digest(fixture.read_bytes()),
            'identity':retriever.identity,'document_count':len(retriever.documents),'chunk_count':len(retriever.chunks),
            'startup_seconds':retriever.startup_seconds,'summary':summary,'results':rows}
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
    return summary


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[2])
    parser.add_argument('--historical',action='store_true')
    parser.add_argument('--cache',type=Path)
    parser.add_argument('--query')
    parser.add_argument('--queries',type=Path)
    parser.add_argument('--output',type=Path)
    parser.add_argument('--k',type=int,default=5)
    parser.add_argument('--contexts',action='store_true')
    parser.add_argument('--source',help='Explicitly follow this exact source route from --query')
    args=parser.parse_args()
    if args.output:
        validate_output_path(args.root, args.output, *([args.queries] if args.queries else []))
    retriever=Retriever(args.root,historical=args.historical,cache=args.cache)
    if args.queries:
        if not args.output:parser.error('--queries requires --output')
        print(json.dumps(evaluate(retriever,args.queries,args.output,args.k,args.contexts),indent=2))
    elif args.query:
        result=retriever.query(args.query,args.k)
        if args.source:result['followed_source']=retriever.read_source(result,args.source)
        rendered=json.dumps(result,indent=2,ensure_ascii=False)+'\n'
        if args.output:args.output.write_text(rendered,encoding='utf-8')
        else:print(rendered)
    else:parser.error('Supply --query or --queries')

if __name__=='__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        print(json.dumps({'status':'refused', 'error':str(exc), 'answer_supplied':False}))
        raise SystemExit(2)
