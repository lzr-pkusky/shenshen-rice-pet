import datetime,json,os,subprocess,sys,tempfile,uuid
from pathlib import Path
app=(Path(sys.argv[1]).resolve()/'Contents/MacOS/Shenshen')
with tempfile.TemporaryDirectory() as td:
    folder=Path(td)/'sessions'/datetime.datetime.now().strftime('%Y/%m/%d')
    folder.mkdir(parents=True)
    root,child,failed=[str(uuid.uuid4()) for _ in range(3)]
    for ident,role,name,event in [(failed,'','失败示例',('event_msg',{'type':'turn_failed','message':'fixture failure'})),(root,'','图谱分析',('event_msg',{'type':'exec_approval_request','command':['pytest','-q']})),(child,'校验','数据清洗',('response_item',{'type':'function_call','name':'exec_command','call_id':'abc','arguments':'{"cmd":"git diff"}'}))]:
        project=Path(td)/name;project.mkdir()
        events=[('session_meta',{'id':ident,'parent_thread_id':root if role else '', 'agent_path':role,'cwd':str(project),'originator':'codex_cli_rs'}),('event_msg',{'type':'task_started','turn_id':str(uuid.uuid4())}),event]
        (folder/(ident+'.jsonl')).write_text(''.join(json.dumps({'type':g,'payload':p},ensure_ascii=False)+'\n' for g,p in events))
    expired=None
    for age in [7,25]:
        ident=str(uuid.uuid4())
        stamp=(datetime.datetime.now(datetime.timezone.utc)-datetime.timedelta(minutes=age)).isoformat(timespec='milliseconds')
        rows=[('session_meta',{'id':ident,'cwd':td}),('event_msg',{'type':'task_started','turn_id':ident})]
        (folder/(ident+'.jsonl')).write_text(''.join(json.dumps({'timestamp':stamp,'type':g,'payload':p})+'\n' for g,p in rows))
        if age==25:expired=folder/(ident+'.jsonl')
    env={**os.environ,'CODEX_HOME':td,'SHENSHEN_QA_SUITE':'local.shenshen.qa.'+str(uuid.uuid4())}
    for args in ([],['--verify-dismissed']):
        subprocess.run([str(app),'--verify-logs',*args],env=env,timeout=35,check=True)
    with tempfile.TemporaryDirectory() as orphanHome:
        isolated=Path(orphanHome)/folder.relative_to(td)
        isolated.mkdir(parents=True)
        (isolated/expired.name).write_bytes(expired.read_bytes())
        subprocess.run([str(app),'--verify-logs','--verify-orphan'],env={**env,'CODEX_HOME':orphanHome},timeout=35,check=True)
