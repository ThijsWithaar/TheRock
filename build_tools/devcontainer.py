#!/usr/bin/env python3
"""
Start a .devcontainer/devcontainer.json in an interactive docker session

The session is removed after shutdown, just like a devcontainer in VS-Code
"""

import hashlib
import json
import os
from pathlib import Path
import signal
import string
import subprocess
import sys


def load_devcontainer_json(fn:Path):
    """Load a devcontainer.json, stripping comments, merging all features"""
    with open(fn, 'r') as f:
        content = ""
        for line in f.readlines():
            if line.lstrip().startswith("//"):
                continue
            content += line + "\n"
    dc = json.loads(content)
    for f in dc.get('features', []):
        fns = fn.parent / f / 'devcontainer-feature.json'
        dcf = load_devcontainer_json(fns)
        dcf.update(dc) # dc overwrites feature settings
        dc = dcf
    return dc


def calculate_hash(dc, devcontainer_path):
    """Calculate hash of a parsed devcontainer.json, with all it's dependencies"""
    m = hashlib.sha256()
    dcs = json.dumps(dc, sort_keys=True, default=str)
    m.update(dcs.encode("utf-8"))
    df = dockerfilename_absolute(dc, devcontainer_path)
    if df is not None:
        with open(df, 'rb') as f:
            m.update(f.read())
    for f in dc.get('features'):
        #print(f'Adding hash of feature {f}')
        fs = devcontainer_path / f / 'devcontainer-feature.json'
        with open(fs, 'rb') as f:
            m.update(f.read())
    return m.hexdigest()[:8]


def apply_vars(src, var_dict):
    """Apply the variables to string `str`"""
    src2 = src.replace(':', '_') # string.Template doesn't like the semicolon
    tp = string.Template(src2)
    # Add local environment to the variables:
    for id_ in tp.get_identifiers():
        if id_.startswith('localEnv_'):
            en = id_.split('localEnv_')[1]
            var_dict[id_] = os.getenv(en)
    return tp.substitute(var_dict)


def mount_args(mount:dict, var_dict):
    """Convert mount options from a dictionary to a command-line option"""
    tp = mount['type']
    src = apply_vars(mount['source'], var_dict)
    tgt = mount['target']
    ma = f"type={tp},source={src},target={tgt}"
    return ['--mount', ma]


def dockerfilename_absolute(dc, devcontainer_path:Path):
    df = dc.get('dockerFile')
    if df:
        if not Path(df).is_absolute():
            df = str((devcontainer_path / df).resolve())
    return df


def build_docker(dc:dict, devcontainer_path:Path, tag="devcontainer_py"):
    """Create command line arguments for `docker build`"""
    if not 'build' in dc:
        tag = dc['image']
        return None, tag

    build = dc['build']
    cmd = ['docker','build']
    df = dockerfilename_absolute(dc, devcontainer_path)
    workdir = Path(df).parent if df is not None else None
    if df:
        cmd.extend(['-f', df])
    target = build.get('target')
    if target:
        cmd.extend(['--target', target])
    # ToDo: opt = dc['build'].get('target')
    cmd.extend(['-t', tag])
    cmd.append('.')
    return cmd, tag, workdir


def run_docker(dc, devcontainer_path, tag, args=[]):
    """Create command line arguments for `docker run`"""
    var_dict = {
        'localWorkspaceFolder': str(devcontainer_path.parent.resolve())
    }
    cmd_run = ['docker', 'run', '--rm']
    if len(args) == 0:
        cmd_run.append('-it')
    else:
        cmd_run.append('--init') # This should allow Ctrl-C to work, while still exiting after the command has finished

    if 'runargs' in dc:
        runargs = dc['runargs']
        cmd_run.exend(runargs)

    if 'mounts' in dc:
        for mount in dc['mounts']:
            cmd_run.extend(['--mount', apply_vars(mount, var_dict)])

    if 'workspaceMount' in dc:
        mount = dc['workspaceMount']
        cmd_run.extend(['--mount', apply_vars(mount, var_dict)])
        
    if 'workspaceFolder' in dc:
        wf = dc['workspaceFolder']
        cmd_run.extend(['-w', wf])

    if 'containerEnv' in dc:
        for k,v in dc['containerEnv'].items():
            v = apply_vars(v, var_dict)
            cmd_run.extend(['-e', f'{k}={v}'])

    if 'remoteEnv' in dc:
        for k,v in dc['remoteEnv'].items():
            v = apply_vars(v, var_dict)
            cmd_run.extend(['-e', f'{k}={v}'])

    if 'remoteUser' in dc:
        usr = dc['remoteUser']
        cmd_run.extend(['-u', usr])

    cmd_run.append(tag)
    if args is not None:
        cmd_run.extend(args)
    return cmd_run


def scan_containers(ptdc):
    """Returns a dictionary of all containers in the path"""
    containers = {}
    if (ptdc / 'devcontainer.json').is_file():
        containers[''] = ptdc / 'devcontainer.json'
    for fndc in ptdc.glob('*/devcontainer.json'):
        containers[fndc.parent.stem] = fndc
    return containers


command_args = sys.argv[1:]

# Debugging
#os.chdir('/home/thijs/Source/TheRock'); command_args = ['debian-trixie']


devcontainer_path = Path('.devcontainer')
containers = scan_containers(devcontainer_path)
if len(containers) > 1:
    if len(command_args) < 1:
        cl = ', '.join(containers.keys())
        print(f'Specify the container name. Select from:\n\t{cl}')
        sys.exit(-1)
    cname = command_args[0]
    command_args = command_args[1:]
    print(f'Selecting container {cname}')
    fn = containers[cname]
elif len(containers) == 1:
    fn = list(containers.values())[0]
else:
    print(f'Could not find devcontainers in {devcontainer_path}')
    sys.exit(-2)

# Parse the devcontainer.json
dc = load_devcontainer_json(fn)

dchash = calculate_hash(dc, fn.parent)
tag_default = f'devcontainer_{dchash}'

cmd_build, tag, workdir_build = build_docker(dc, fn.parent, tag=tag_default)
cmd_run = run_docker(dc, devcontainer_path=fn.parent, tag=tag, args=command_args)


# Execute the check-, build- and run-docker commands
os.chdir(workdir_build)
rv = subprocess.run(['docker', 'image', 'inspect', tag], 
                    cwd=workdir_build,
                    stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL) # No output
if cmd_build is not None and rv.returncode != 0:
    print(' '.join(cmd_build))
    proc_build = subprocess.Popen(cmd_build, stderr=subprocess.STDOUT)
    rw = proc_build.wait() # Non-interactive, but live output
    if rw != 0:
        print("Docker build failed")
        sys.exit(-2)

cmd_str = ' '.join(cmd_run)
print(f'Starting Docker:\n{cmd_str}\n')
try:
    with subprocess.Popen(cmd_run) as proc_run:
        proc_run.communicate() # Interactive
except KeyboardInterrupt:
    proc_run.send_signal(signal.SIGINT)
sys.exit(proc_run.returncode)
