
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

    ${DRY_RUN} git fetch || return 1
  
    ${DRY_RUN} git checkout -f origin/${GERRIT_BRANCH} || return 1
    cp -f ${SCRIPTS_PATH}/cinder_tempest_plugin/local.conf ./
  
    popd
    return 0
}


run_cinder_tempest_plugin() {
    local result=0
    
    pull_cinder_tempest_plugin || return 1

    pushd ${tempest_path}    
    ${DRY_RUN} . .tox/venv/bin/activate
    ${DRY_RUN} pip install -e ${workdir} >${LOGS_PATH}/cinder_tempest_plugin/install.log 2>&1
    ${DRY_RUN} tempest run --regex cinder_tempest_plugin >${LOGS_PATH}/cinder_tempest_plugin/cinder_tempest_plugin.log 2>&1
    result=$?

    ${DRY_RUN} deactivate
    popd
    return ${result}
}
