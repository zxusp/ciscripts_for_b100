
GIT_URL="ssh://xuemzh@review.opendev.org:29418/openstack/cinder-tempest-plugin"
workdir="${STACK_PATH}/cinder-tempest-plugin"
tempest_path="${STACK_PATH}/tempest"

pull_cinder_tempest_plugin() {    
    if [ -d ${workdir} ]; then
        pushd "${workdir}"
    else
        mkdir -p "${workdir}"
        pushd "${workdir}"
        git init
        git remote add origin "${GIT_URL}"
    fi

    ${DRY_RUN} git fetch || { popd; return 1; }
  
    ${DRY_RUN} git checkout -f origin/${GERRIT_BRANCH} || { popd; return 1; }
    cp -f ${SCRIPTS_PATH}/cinder_tempest_plugin/local.conf ./
  
    popd
    return 0
}


run_cinder_tempest_plugin() {
    local result=0
    mkdir -p ${LOGS_PATH}/cinder_tempest_plugin

    pull_cinder_tempest_plugin >&${LOGS_PATH}/cinder_tempest_plugin/pull.log 2>&1 || return 1

    pushd ${tempest_path}    
    ${DRY_RUN} . .tox/venv/bin/activate || { popd; return 1; }

    ${DRY_RUN} pip install -e ${workdir} >${LOGS_PATH}/cinder_tempest_plugin/install.log 2>&1 && \
    ${DRY_RUN} tempest run --regex cinder_tempest_plugin >${LOGS_PATH}/cinder_tempest_plugin/cinder_tempest_plugin.log 2>&1
    result=$?

    ${DRY_RUN} deactivate
    popd
    return ${result}
}
