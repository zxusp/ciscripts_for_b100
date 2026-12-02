
declare -g LOG_START_TIME

function init_logs() {
    rm -rf ${LOGS_PATH}
    mkdir -p ${LOGS_PATH}

    LOG_START_TIME=$(date '+%Y-%m-%d %H:%M:%S')
    copy_etc
}


function copy_push_logs() {
    local target_dir=${WORKSPACE}/logs_for_b100/logs/${GERRIT_CHANGE_NUMBER}

    mkdir -p ${target_dir}
    (
        cd ${target_dir} || return 1

        git reset --hard
        git pull
        git rm -rf *
        cp -a ${LOGS_PATH}/* ${target_dir}/
        git add .
        git commit -m "Build ${BUILD_NUMBER} logs for ${GERRIT_BRANCH} change ${GERRIT_CHANGE_NUMBER}:${GERRIT_PATCHSET_NUMBER}"
        git push
    )
}

function save_logs() {
    local result=0
    if [ -n "${GERRIT_CHANGE_NUMBER}" ]; then
      copy_openstack_running_logs
      copy_push_logs || return 1
    else
      echo None Gerrit Change Skip Save Logs
    fi
    return ${result}
}

checkout_project() {
    local project=$1
    local branch=$2

    mkdir -p ${DEVSTACK_PATH}/${project}
    pushd ${DEVSTACK_PATH}/${project}

    if [ ! -d .git ]; then
        git init || { popd; return 1; }
        git remote add origin https://opendev.org/openstack/${project}.git || { popd; return 1; }
    fi

    git fetch origin ${branch} || { popd; return 1; }
    git checkout -f FETCH_HEAD || { popd; return 1; }
    echo "Checkout ${project} ${branch} success $(git log -1 --pretty=format:"%h %s")"
    echo ""

    popd
    return 0
}

checkout_projects=(
    "requirements"
    "nova"
    "cinder"
    "glance"
    "os-brick"
    "keystone"
    "neutron"
    "horizon"
    "tempest"
)

pull_projects=(
    "os-testr"
    "os-test-images"
    "placement"
    "novnc"
)

function checkout_allprojects() {
    for project in "${checkout_projects[@]}"; do
        checkout_project "${project}" "${GERRIT_BRANCH}" || return 1
    done
    return 0
}

checkout_devstack() {
    if [ ! -d .git ]; then
        git init || return 1
        git remote add origin https://opendev.org/openstack/devstack.git || return 1
        return 1
    fi

    git fetch origin master || return 1
    git checkout -f origin/master || return 1
    return 0
}

function install_devstack() {
    local result=0

    mkdir -p ${DEVSTACK_PATH}
    mkdir -p ${LOGS_PATH}/devstack

    pushd ${DEVSTACK_PATH}
    checkout_devstack &>${LOGS_PATH}/devstack/checkout_devstack.log || { popd; return 1; }


    cp ${SCRIPTS_PATH}/local.conf ./
    cp ./local.conf ${LOGS_PATH}/devstack

    ${DRY_RUN} ./unstack.sh >${LOGS_PATH}/devstack/unstack.log 2>&1
    ${DRY_RUN} ./clean.sh >${LOGS_PATH}/devstack/clean.log 2>&1

    # clean all logs 
    rm -rf ${STACK_PATH}/logs/* 
    echo Devstack Cleaned

    checkout_allprojects &>${LOGS_PATH}/devstack/checkout_allprojects.log || { popd; return 1; }

    # update change and run stack.sh to install devstack
    ${DRY_RUN} ${SCRIPTS_PATH}/install_with_gerrit.sh >${LOGS_PATH}/devstack/install.log 2>&1
    result=$?
    
    popd
    return ${result}
}

function check_devstack() {
    local result
    pushd ${DEVSTACK_PATH}

    ${DRY_RUN} ./run_tests.sh >${LOGS_PATH}/devstack/check.log 2>&1
    result=$?

    popd
    return ${result}
}

function run_smoke_tempest() {
    local result=0
    mkdir -p ${LOGS_PATH}/tempest
    pushd ${TEMPEST_PATH}

    ${DRY_RUN} tox -e smoke >${LOGS_PATH}/tempest/smoke.log 2>&1
    result=$?
    popd
    return ${result}
}

function run_storage_tempest() {
    local result=0
    mkdir -p ${LOGS_PATH}/tempest
    pushd ${TEMPEST_PATH}

    ${DRY_RUN} tox -e integrated-storage >${LOGS_PATH}/tempest/storage.log 2>&1
    result=$?

    popd
    return ${result}
}

etc_components=(
    cinder
    glance
    keystone
    neutron
)

function copy_etc() {
    local component
    local source_path
    local dest_path="${LOGS_PATH}/etc"
    local copy_log_file="${dest_path}/copy_etc.log"

    mkdir -p "${dest_path}"
    {
        for component in "${etc_components[@]}"; do
            source_path="/etc/${component}"
            if [[ -d "${source_path}" ]]; then
                cp -r --no-preserve=ownership "${source_path}" "${dest_path}"
            else
                echo "skip: ${source_path} not exists"
            fi
        done
    }>"${copy_log_file}" 2>&1
}

servers=(
    c-sch
    c-vol
    keystone
    placement-api
    n-sch
    n-cpu
    neutron-api
    etcd
    dstat
)
function copy_openstack_running_logs() {
    local dest_path="${LOGS_PATH}/openstack"
    local copy_log_file="${dest_path}/copy_open_stack_running.log"

    mkdir -p "${dest_path}"
    {
        for server_name in "${servers[@]}"; do
            journalctl --no-pager -u "devstack@${server_name}.service" --since "${LOG_START_TIME}" > "${dest_path}/${server_name}.log"
        done
    } >"${copy_log_file}" 2>&1
}
