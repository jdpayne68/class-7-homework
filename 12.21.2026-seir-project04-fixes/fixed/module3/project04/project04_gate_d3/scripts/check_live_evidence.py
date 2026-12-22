"""Read-only signed CloudWatch evidence acceptance checker, not a live attack tool."""
import argparse,json,sys
from pathlib import Path
from uuid import UUID
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from adversarial.acceptance import assess

def main():
    p=argparse.ArgumentParser()
    src=p.add_mutually_exclusive_group(required=True)
    src.add_argument('--collection',type=Path,help='saved D2 output (can never PASS: file is not re-verified)')
    src.add_argument('--recollect',type=Path,metavar='TRUST_CONFIG',help='re-read CloudWatch and re-verify signatures')
    p.add_argument('--start-ms',type=int)
    p.add_argument('--end-ms',type=int)
    p.add_argument('--incident-id',required=True,type=UUID)
    p.add_argument('--correlation-id',required=True,type=UUID)
    p.add_argument('--output',required=True,type=Path)
    args=p.parse_args()
    if args.output.exists():p.error('refuse to overwrite previous evidence')
    try:
        if args.recollect:
            # Student fix (A1-A3): evidence is re-read via IAM and re-verified against pinned keys here,
            # so an edited or hand-written JSON collection cannot produce PASS.
            from collectors.cli import read_config
            from collectors.cloudwatch import SourceLogGroup, fetch_events
            from collectors.ingest import ingest_lines, safe_output
            from evidence.provenance import TrustRegistry
            if args.start_ms is None or args.end_ms is None: raise ValueError('--recollect needs --start-ms/--end-ms')
            cfg=read_config(args.recollect)
            groups=[SourceLogGroup(g['source'],g['log_group'],g.get('stream_prefix','')) for g in cfg['log_groups']]
            entries=fetch_events(groups=groups,start_ms=args.start_ms,end_ms=args.end_ms)
            collection=safe_output(ingest_lines(entries,TrustRegistry.from_config({'keys':cfg['keys']}),
                                   transport='cloudwatch_iam',window_ms=(args.start_ms,args.end_ms)))
            assessment=assess(collection,args.incident_id,args.correlation_id,signatures_reverified=True)
        else:
            assessment=assess(json.loads(args.collection.read_text()),args.incident_id,args.correlation_id)
    except (ValueError,KeyError,TypeError) as exc:
        print(f'FAIL: invalid evidence ({type(exc).__name__})',file=sys.stderr)
        return 2
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(assessment.model_dump_json(indent=2)+'\n')
    print(f'{assessment.status}: D3 signed CloudWatch trace assessment; additional live checks still required')
    return 0 if assessment.status=='PASS' else 2
if __name__=='__main__':sys.exit(main())
